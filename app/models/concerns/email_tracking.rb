require 'active_support/concern'

# Tracks whether petitioners have been emailed about a record, using the
# `email_count`, `emails_requested_at` and `emails_enqueued_at` columns.
#
# Including models must set `email_count_tracked_from` to the time they
# started recording emails, as before then we can't know whether
# petitioners were emailed.
module EmailTracking
  extend ActiveSupport::Concern

  included do
    class_attribute :email_count_tracked_from, instance_accessor: false
  end

  def email_count_tracked_from
    self.class.email_count_tracked_from || raise(NotImplementedError, "#{self.class.name} must set email_count_tracked_from")
  end

  def emails_pending?
    return false unless emails_requested_at?

    emails_enqueued_at.nil? || emails_enqueued_at < emails_requested_at
  end

  def emails_status_unknown?
    return false if emails_enqueued_at? || emails_requested_at?

    created_at < email_count_tracked_from
  end
end
