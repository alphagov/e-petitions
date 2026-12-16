module TimelineHelper
  PetitionEvent = Struct.new(:event, :timestamp, :context, :position) do
    include Comparable

    # Ruby's sort isn't stable so use the position the event
    # was added to break ties between events on the same day
    def <=>(other)
      [timestamp, position] <=> [other.timestamp, other.position]
    end

    def path
      "petitions/events/#{event}"
    end
  end

  class PetitionTimeline
    include Enumerable

    def initialize
      @events = []
      @size = 0
    end

    def <<(event)
      tap { @events << increment(event) }
    end

    def each(&block)
      @events.sort.each(&block)
    end

    private

    def increment(event)
      event.tap do
        event.position = @size
        @size += 1
      end
    end
  end

  def petition_timeline(petition)
    return unless petition.published?

    events = PetitionTimeline.new
    events << PetitionEvent.new(:petition_published, petition.published_at, nil)

    if petition.closed?
      events << PetitionEvent.new(:petition_closed, petition.closed_at, nil)
    end

    if petition.response_threshold_reached_at?
      events << PetitionEvent.new(:response_threshold_reached, petition.response_threshold_reached_at, nil)
    end

    # Add the responses oldest first so that the latest response is shown
    # first when responses are published on the same day
    petition.government_responses.reverse_each do |government_response|
      events << PetitionEvent.new(:government_responded, government_response.responded_on, government_response)
    end

    if petition.debate_threshold_reached_at?
      events << PetitionEvent.new(:debate_threshold_reached, petition.debate_threshold_reached_at, nil)
    end

    if petition.debate_scheduled_on?
      events << PetitionEvent.new(:debate_scheduled, petition.debate_scheduled_on, nil)
    end

    if debate_outcome = petition.debate_outcome
      if debate_outcome.debated?
        events << PetitionEvent.new(:parliament_debated, debate_outcome.debated_on, debate_outcome)
      else
        events << PetitionEvent.new(:parliament_did_not_debate, petition.debate_outcome_at, debate_outcome)
      end
    elsif petition.debated?
      events << PetitionEvent.new(:parliament_debated_pending_outcome, petition.scheduled_debate_date, petition)
    end

    petition.emails.each do |email|
      events << PetitionEvent.new(:related_activity, email.occurred_on, email)
    end

    yield events
  end

  def latest_government_response?(petition, government_response)
    government_response == petition.government_response
  end

  def government_response_heading(petition, government_response)
    if petition.government_responses.size > 1
      "Government’s #{government_response.response_type || "original"} response to this petition"
    else
      "Government responded to this petition"
    end
  end
end
