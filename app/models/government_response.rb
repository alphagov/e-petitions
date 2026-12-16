class GovernmentResponse < ActiveRecord::Base
  include EmailTracking

  RESPONSE_TYPES = %w[revised corrected]

  self.email_count_tracked_from = Time.utc(2026, 12, 16)

  belongs_to :petition, touch: true

  normalizes :response_type, with: -> (response_type) { response_type.presence }

  validates :petition, presence: true
  validates :response_type, inclusion: { in: RESPONSE_TYPES }, allow_nil: true
  validates :response_type, presence: true, unless: :original?
  validates :summary, presence: true, length: { maximum: 200 }
  validates :details, length: { maximum: 6000 }, allow_blank: true
  validates :responded_on, presence: true

  after_create do
    unless petition.government_response_at?
      Appsignal.increment_counter("petition.responded", 1)
      petition.touch(:government_response_at)
    end
  end

  after_save do
    petition.update_columns(response_state: "responded")

    # Update site in case it affects the home page
    Site.touch
  end

  after_destroy do
    unless petition.archived?
      if petition.government_responses.exists?
        # This prevents any enqueued email jobs for this response from being sent
        petition.set_email_requested_at_for("government_response") if latest?
      else
        Appsignal.increment_counter("petition.responded", -1)

        # This prevents any enqueued email jobs from being sent
        petition.set_email_requested_at_for("government_response")

        # This removes the petition from the 'Government response' list
        petition.update_columns(
          government_response_at: nil,
          response_state: response_state_after_destruction
        )
      end

      # Update site in case it affects the home page
      Site.touch
    end
  end

  def responded_on
    super || default_responded_on
  end

  # The original response is the first one created for the petition -
  # any later responses are either revisions or corrections of it.
  def original?
    return true unless petition

    other_responses = petition.government_responses.where.not(id: id)
    other_responses = other_responses.where(created_at: ...created_at) if persisted?
    other_responses.none?
  end

  private

  def latest?
    petition.government_responses.where(created_at: created_at..).none?
  end

  def default_responded_on
    if petition && petition.government_response_at
      petition.government_response_at.to_date
    elsif created_at
      created_at.to_date
    elsif new_record?
      Date.current
    end
  end

  def response_state_after_destruction
    petition.response_threshold_reached_at? ? "awaiting" : "pending"
  end
end
