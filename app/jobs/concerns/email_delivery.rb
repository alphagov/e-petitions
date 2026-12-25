require 'net/smtp'

module EmailDelivery
  # Send an email to a batch of recipients informing them about a petition that they have signed
  # Implemented as a custom job rather than using action mailers #deliver_later so we can do
  # extra checking before sending each email and reuse the SMTP connection across the batch

  extend ActiveSupport::Concern

  PERMANENT_FAILURES = [
    Net::SMTPFatalError,
    Net::SMTPSyntaxError
  ]

  TEMPORARY_FAILURES = [
    Net::SMTPAuthenticationError,
    Net::OpenTimeout,
    Net::SMTPServerBusy,
    Errno::ECONNRESET,
    Errno::ECONNREFUSED,
    Errno::ETIMEDOUT,
    Timeout::Error,
    EOFError,
    IOError,
    SocketError
  ]

  included do
    before_perform :set_appsignal_namespace

    attr_reader :signature, :timestamp_name, :petition, :requested_at
    queue_as :low_priority

    rescue_from *PERMANENT_FAILURES do |exception|
      log_exception(exception)
      report_permanent_failure(exception)
    end

    rescue_from *TEMPORARY_FAILURES do |exception|
      log_exception(exception)
      retry_job
    end
  end

  def perform(args)
    @petition = args[:petition]
    @requested_at = args[:requested_at].in_time_zone
    @timestamp_name = args[:timestamp_name]

    # Jobs enqueued before batching was introduced have a single signature
    # TODO: remove the fallback once those jobs have been processed
    signature_ids = args.fetch(:signature_ids) { [args.fetch(:signature).id] }

    return unless petition_has_not_been_updated?

    signatures = signatures_to_email(signature_ids)
    return if signatures.empty?

    sent = 0

    with_mail_connection do |deliver|
      signatures.each do |signature|
        @signature = signature

        deliver.call(create_email)
        record_email_sent
        sent += 1
      end
    end
  rescue *PERMANENT_FAILURES => exception
    # SES accepts mail for any well-formed recipient and reports bounces
    # asynchronously, so a permanent failure during the SMTP session is
    # almost always account or message wide (e.g. an unverified sender
    # identity) and would fail for every remaining email in the batch.
    log_exception(exception)

    if signatures
      unsent = signatures.size - sent

      logger.info("Stopped #{self.class.name} for #{petition.action} after a permanent failure - #{unsent} of #{signatures.size} emails were not sent")
      report_permanent_failure(exception, unsent: unsent, batch_size: signatures.size)
    else
      report_permanent_failure(exception)
    end
  end

  private

  # The delivery jobs are in `ignore_actions` in config/appsignal.yml, so
  # errors attached to the job's own transaction are dropped. `send_error`
  # creates a separate transaction under a different action so it's reported.
  def report_permanent_failure(exception, **tags)
    Appsignal.send_error(exception) do |transaction|
      transaction.set_namespace("email")
      transaction.set_action("#{self.class.name}#deliver_batch")
      transaction.add_tags(petition_id: petition&.id, timestamp_name: timestamp_name, **tags)
    end
  end

  def log_exception(exception)
    logger.info(log_message(exception))
  end

  def log_message(exception)
    if signature
      "#{exception.class.name} while sending email for #{self.class.name} to: #{signature.email} for #{petition.action}"
    else
      "#{exception.class.name} while sending email for #{self.class.name} for #{petition.action}"
    end
  end

  # Filters out any signatures that have already been sent the email, e.g.
  # when a batch is retried after a temporary failure part way through.
  def signatures_to_email(signature_ids)
    petition.signatures_to_email_for(timestamp_name).where(id: signature_ids).order(:id).to_a
  end

  # Yields a callable that delivers an email. When delivering via SMTP the
  # same connection is reused for every email in the batch, avoiding a new
  # TCP connection, TLS handshake and authentication for each one.
  def with_mail_connection
    if ActionMailer::Base.delivery_method == :smtp
      # Use Mail's own session setup so that TLS, timeouts and authentication
      # are configured exactly as they would be for a regular SMTP delivery.
      Mail::SMTP.new(ActionMailer::Base.smtp_settings).send(:start_smtp_session) do |connection|
        yield ->(email) { deliver_over_connection(connection, email) }
      end
    else
      yield ->(email) { email.deliver_now }
    end
  end

  def deliver_over_connection(connection, email)
    # Swap the delivery method on the message but still deliver via
    # ActionMailer so that interceptors, observers and instrumentation run.
    email.message.delivery_method(Mail::SMTPConnection, connection: connection)
    email.deliver_now
  end

  def mailer
    case petition
    when Archived::Petition
      Archived::PetitionMailer
    when Petition
      PetitionMailer
    else
      raise ArgumentError, "Unknown petition type: #{petition.class}"
    end
  end

  def create_email
    raise NotImplementedError.new "Including classes must implement #create_email method"
  end

  def record_email_sent
    signature.set_email_sent_at_for timestamp_name, to: petition_timestamp
  end

  def petition_timestamp
    @petition_timestamp ||= petition.get_email_requested_at_for(timestamp_name)
  end

  # We do not want to send the email if the petition has been updated
  # As email sending is enqueued straight after a petition has been updated
  def petition_has_not_been_updated?
    (petition_timestamp - requested_at.in_time_zone).abs < 1
  end

  def set_appsignal_namespace
    Appsignal.set_namespace("email")
  end
end
