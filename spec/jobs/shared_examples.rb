RSpec.shared_examples_for "job to enqueue signatory mailing jobs" do |work_proc|
  let(:requested_at) { Time.current.change(usec: 0) }
  let(:requested_at_as_string) { requested_at.getutc.iso8601(6) }

  unless work_proc.present?
    work_proc = -> {
      subject.perform(petition: petition, requested_at: requested_at_as_string)
    }
  end

  before do
    allow(petition).to receive_message_chain(:signatures_to_email_for, :in_batches).and_yield(signature.class.where(id: signature.id))
  end

  describe '.run_later_tonight' do
    let(:petition_gid) { { "_aj_globalid" => petition.to_global_id.to_s } }

    let(:queue_size) { enqueued_jobs.size }
    let(:enqueued_job) { enqueued_jobs.first }
    let(:job_class) { enqueued_job[:job] }
    let(:queued_at) { enqueued_job[:at] }
    let(:job_arguments) { enqueued_job[:args][0] }

    let(:window_duration) { 240.minutes + 60.seconds }
    let(:window_start) { requested_at.end_of_day.to_f }
    let(:window_end) { window_start + window_duration.to_f }
    let(:execution_window) { window_start..window_end }

    around do |example|
      travel_to requested_at do
        example.run
      end
    end

    before do
      described_class.run_later_tonight(**arguments)
    end

    it 'queues up a job' do
      expect(queue_size).to eq 1
      expect(job_class).to eq described_class
    end

    it 'sets the job to run between midnight and 4am tomorrow' do
      expect(queued_at).to be_in(execution_window)
    end

    it 'queues up the job to run with the petition and timestamp supplied as args' do
      expect(job_arguments['petition']).to eq petition_gid
      expect(job_arguments['requested_at']).to eq requested_at_as_string
    end
  end

  context "when the petition has not been updated" do
    it "enqueues a job to send an email to each signatory" do
      instance_exec(&work_proc)
      expect(enqueued_jobs.size).to eq(1)
    end

    it "the job is the correct type for the type of notification" do
      instance_exec(&work_proc)
      job = enqueued_jobs.first
      expect(job[:job]).to eq(subject.email_delivery_job_class)
    end

    it "the job has the expected arguments" do
      instance_exec(&work_proc)
      args = enqueued_jobs.first[:args].first

      expect(args["signature_ids"]).to eq([signature.id])
      expect(args["timestamp_name"]).to eq(subject.timestamp_name)
      expect(args["requested_at"]).to eq(requested_at_as_string)
    end
  end

  context "when the petition has been updated" do
    before do
      petition.set_email_requested_at_for(subject.timestamp_name, to: requested_at + 5.minutes )
    end

    it "does not enqueue any jobs to send emails" do
      instance_exec(&work_proc)
      expect(enqueued_jobs).to be_empty
    end
  end
end

RSpec.shared_examples_for "a job to send an signatory email" do
  let(:job) { described_class.new(arguments) }

  context "when the petition has not been updated" do
    let(:mail_object) { double(:mail_object) }

    it "uses the correct mailer to generate the email" do
      expect(job).to receive(:create_email).and_call_original
      job.perform_now
    end

    it "delivers the email returned by #create_email" do
      expect(job).to receive(:create_email).and_return(mail_object)
      expect(mail_object).to receive(:deliver_now)
      job.perform_now
    end

    it "does sends the email" do
      expect { job.perform_now }.to change(ActionMailer::Base.deliveries, :size).by(1)
    end

    it "records the email being sent" do
      expect {
        job.perform_now
      }.to change {
        signature.reload.get_email_sent_at_for(timestamp_name)
      }.from(nil).to(requested_at)
    end

    context "an email has already been sent for the petition to this signatory" do
      before do
        signature.set_email_sent_at_for timestamp_name, to: petition.get_email_requested_at_for(timestamp_name)
      end

      it "does not send any email" do
        expect { job.perform_now }.not_to change(ActionMailer::Base.deliveries, :size)
      end

      it "does not record any email being sent" do
        expect {
          job.perform_now
        }.not_to change {
          signature.reload.get_email_sent_at_for(timestamp_name)
        }
      end
    end

    context "email sending fails" do
      shared_examples_for "catching errors during individual email sending" do
        let(:logger) { job.logger }

        it "captures the error and doesn't re-raise it" do
          job.perform_now
        end

        it "logs the email sending error as information" do
          allow(logger).to receive(:info)
          job.perform_now
          expect(logger).to have_received(:info).with(/#{Regexp.escape(exception_class.name)}/)
        end

        it "does not mark the signature" do
          expect {
            job.perform_now
          }.not_to change {
            signature.reload.get_email_sent_at_for(timestamp_name)
          }
        end
      end

      shared_examples_for "reporting the error to AppSignal" do
        it "sends the error to AppSignal under an action that isn't ignored" do
          transaction = instance_spy(Appsignal::Transaction)
          allow(Appsignal).to receive(:send_error).and_yield(transaction)

          job.perform_now

          expect(Appsignal).to have_received(:send_error).with(an_instance_of(exception_class)).once
          expect(transaction).to have_received(:set_namespace).with("email")
          expect(transaction).to have_received(:set_action).with("#{described_class.name}#deliver_batch")
          expect(transaction).to have_received(:add_tags).with(hash_including(petition_id: petition.id, timestamp_name: timestamp_name))
        end
      end

      shared_examples_for "not reporting the error to AppSignal" do
        it "doesn't send the error to AppSignal" do
          expect(Appsignal).not_to receive(:send_error)
          job.perform_now
        end
      end

      shared_examples_for "retrying the email delivery" do
        it "retries the job" do
          expect(job).to receive(:retry_job)
          job.perform_now
        end
      end

      shared_examples_for "not retrying the email delivery" do
        it "doesn't retry the job" do
          expect(job).not_to receive(:retry_job)
          job.perform_now
        end
      end

      before do
        expect(job).to receive(:create_email).and_raise(exception_class, "Error message")
      end

      context "with a fatal SMTP error" do
        let(:exception_class) { Net::SMTPFatalError }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "not retrying the email delivery"
        it_behaves_like "reporting the error to AppSignal"
      end

      context "with a SMTP syntax error" do
        let(:exception_class) { Net::SMTPSyntaxError }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "not retrying the email delivery"
        it_behaves_like "reporting the error to AppSignal"
      end

      context "with SMTP authentication error" do
        let(:exception_class) { Net::SMTPAuthenticationError }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with SMTP connection timeout" do
        let(:exception_class) { Net::OpenTimeout }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with SMTP server busy" do
        let(:exception_class) { Net::SMTPServerBusy }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with connection reset" do
        let(:exception_class) { Errno::ECONNRESET }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with connection refused" do
        let(:exception_class) { Errno::ECONNREFUSED }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with connection timeout" do
        let(:exception_class) { Errno::ETIMEDOUT }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with timeout error" do
        let(:exception_class) { Timeout::Error }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with socket error" do
        let(:exception_class) { SocketError }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end

      context "with IO error (e.g. the SMTP connection was closed)" do
        let(:exception_class) { IOError }

        it_behaves_like "catching errors during individual email sending"
        it_behaves_like "retrying the email delivery"
        it_behaves_like "not reporting the error to AppSignal"
      end
    end

    context "when the job was enqueued with a single signature before batching" do
      let(:job) { described_class.new(arguments.except(:signature_ids).merge(signature: signature)) }

      it "sends the email" do
        expect { job.perform_now }.to change(ActionMailer::Base.deliveries, :size).by(1)
      end

      it "records the email being sent" do
        expect {
          job.perform_now
        }.to change {
          signature.reload.get_email_sent_at_for(timestamp_name)
        }.from(nil).to(requested_at)
      end
    end

    context "with a batch of signatures" do
      let(:signature_factory) { signature.is_a?(Archived::Signature) ? :archived_signature : :validated_signature }
      let(:other_signature) { FactoryBot.create(signature_factory, petition: petition) }
      let(:job) { described_class.new(arguments.merge(signature_ids: [signature.id, other_signature.id])) }

      def email_sent_at(signature)
        signature.reload.get_email_sent_at_for(timestamp_name)
      end

      it "sends an email to each signature" do
        expect { job.perform_now }.to change(ActionMailer::Base.deliveries, :size).by(2)
        expect(ActionMailer::Base.deliveries.flat_map(&:to)).to contain_exactly(signature.email, other_signature.email)
      end

      it "records the email being sent for each signature" do
        job.perform_now

        expect(email_sent_at(signature)).to eq(requested_at)
        expect(email_sent_at(other_signature)).to eq(requested_at)
      end

      it "skips signatures that have already been sent the email" do
        signature.set_email_sent_at_for(timestamp_name, to: requested_at)

        expect { job.perform_now }.to change(ActionMailer::Base.deliveries, :size).by(1)
        expect(ActionMailer::Base.deliveries.last.to).to eq([other_signature.email])
      end

      context "when sending fails permanently part way through the batch" do
        before do
          calls = 0

          allow(job).to receive(:create_email).and_wrap_original do |original|
            calls += 1
            calls == 2 ? raise(Net::SMTPFatalError, "554 Message rejected") : original.call
          end
        end

        it "doesn't retry the job" do
          expect(job).not_to receive(:retry_job)
          job.perform_now
        end

        it "stops sending the rest of the batch" do
          expect { job.perform_now }.to change(ActionMailer::Base.deliveries, :size).by(1)
        end

        it "only records the emails that were sent" do
          job.perform_now

          expect(email_sent_at(signature)).to eq(requested_at)
          expect(email_sent_at(other_signature)).to be_nil
        end

        it "logs the error and how many emails were not sent" do
          allow(job.logger).to receive(:info)
          job.perform_now

          expect(job.logger).to have_received(:info).with(/Net::SMTPFatalError while sending email for #{described_class.name} to: #{Regexp.escape(other_signature.email)}/)
          expect(job.logger).to have_received(:info).with(/Stopped #{described_class.name} .* 1 of 2 emails were not sent/)
        end

        it "reports the error to AppSignal once for the batch, tagged with how many emails were not sent" do
          transaction = instance_spy(Appsignal::Transaction)
          allow(Appsignal).to receive(:send_error).and_yield(transaction)

          job.perform_now

          expect(Appsignal).to have_received(:send_error).with(an_instance_of(Net::SMTPFatalError)).once
          expect(transaction).to have_received(:add_tags).with(hash_including(petition_id: petition.id, unsent: 1, batch_size: 2))
        end
      end

      context "when sending to one of the signatures fails temporarily" do
        before do
          calls = 0

          allow(job).to receive(:create_email).and_wrap_original do |original|
            calls += 1
            calls == 2 ? raise(Net::SMTPServerBusy, "421 Busy") : original.call
          end
        end

        it "retries the job" do
          expect(job).to receive(:retry_job)
          job.perform_now
        end

        it "records the emails sent before the failure so they are skipped on retry" do
          job.perform_now

          expect(email_sent_at(signature)).to eq(requested_at)
          expect(email_sent_at(other_signature)).to be_nil
        end
      end

      context "when delivering via SMTP" do
        let(:smtp) { instance_spy(Net::SMTP) }

        before do
          allow(ActionMailer::Base).to receive(:delivery_method).and_return(:smtp)
          allow(Net::SMTP).to receive(:new).and_return(smtp)
          allow(smtp).to receive(:start).and_yield(smtp)
        end

        it "sends every email in the batch over a single connection" do
          job.perform_now

          expect(Net::SMTP).to have_received(:new).once
          expect(smtp).to have_received(:start).once
          expect(smtp).to have_received(:sendmail).twice
        end

        it "records the email being sent for each signature" do
          job.perform_now

          expect(email_sent_at(signature)).to eq(requested_at)
          expect(email_sent_at(other_signature)).to eq(requested_at)
        end

        context "and the server rejects a message" do
          before do
            allow(smtp).to receive(:sendmail).and_raise(Net::SMTPFatalError, "554 Message rejected")
          end

          it "stops sending the rest of the batch over the connection" do
            job.perform_now

            expect(smtp).to have_received(:sendmail).once
            expect(email_sent_at(signature)).to be_nil
            expect(email_sent_at(other_signature)).to be_nil
          end

          it "doesn't retry the job" do
            expect(job).not_to receive(:retry_job)
            job.perform_now
          end
        end
      end
    end
  end

  context "when the petition has been updated" do
    before do
      petition.set_email_requested_at_for(timestamp_name, to: Time.current + 5.minutes )
    end

    it "does not send any email" do
      expect { job.perform_now }.not_to change(ActionMailer::Base.deliveries, :size)
    end

    it "does not record any email being sent" do
      expect {
        job.perform_now
      }.not_to change {
        signature.reload.get_email_sent_at_for(timestamp_name)
      }
    end
  end
end
