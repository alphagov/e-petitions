require 'tempfile'

class ArchivePetitionJob < ApplicationJob
  queue_as :high_priority

  around_perform do |job, block|
    ActiveRecord::Base.no_touching(&block)
  end

  def perform(petition)
    image_tempfile = nil

    unless petition.archived? || parliament.petitions.exists?(petition.id)
      archived_petition = parliament.petitions.create! do |p|
        p.id = petition.id
        p.action = petition.action
        p.background = petition.background
        p.additional_details = petition.additional_details
        p.embedding = petition.embedding
        p.committee_note = petition.committee_note
        p.departments = petition.departments
        p.tags = petition.tags
        p.topics = petition.topics
        p.state = petition.state
        p.response_state = petition.response_state
        p.debate_state = petition.debate_state
        p.special_consideration = petition.special_consideration
        p.anonymized_at = petition.anonymized_at
        p.do_not_anonymize = petition.do_not_anonymize
        p.opened_at = petition.opened_at
        p.closed_at = petition.closed_at
        p.rejected_at = petition.rejected_at
        p.stopped_at = petition.stopped_at
        p.signature_count = petition.signature_count
        p.moderation_threshold_reached_at = petition.moderation_threshold_reached_at
        p.moderation_lag = petition.moderation_lag
        p.moderated_by_id = petition.moderated_by_id
        p.last_signed_at = petition.last_signed_at
        p.response_threshold_reached_at = petition.response_threshold_reached_at
        p.government_response_at = petition.government_response_at
        p.debate_threshold_reached_at = petition.debate_threshold_reached_at
        p.debate_scheduled_at = petition.debate_scheduled_at
        p.debate_scheduled_on = petition.debate_scheduled_on
        p.scheduled_debate_date = petition.scheduled_debate_date
        p.debate_outcome_at = petition.debate_outcome_at
        p.created_at = petition.created_at
        p.updated_at = petition.updated_at
        p.published_at = petition.published_at

        p.state_at_removal = petition.state_at_removal
        p.removed_at = petition.removed_at

        if receipt = petition.email_requested_receipt
          p.email_requested_for_government_response_at = receipt.government_response
          p.email_requested_for_debate_scheduled_at = receipt.debate_scheduled
          p.email_requested_for_debate_outcome_at = receipt.debate_outcome
          p.email_requested_for_petition_email_at = receipt.petition_email
          p.email_requested_for_petition_mailshot_at = receipt.petition_mailshot
        end

        if note = petition.note
          p.build_note do |n|
            n.details = note.details
            n.created_at = note.created_at
            n.updated_at = note.updated_at
          end
        end

        if rejection = petition.rejection
          p.build_rejection do |r|
            r.code = rejection.code
            r.details = rejection.details
            r.created_at = rejection.created_at
            r.updated_at = rejection.updated_at
          end
        end

        petition.emails.each do |email|
          p.emails.build do |e|
            e.subject = email.subject
            e.body = email.body
            e.occurred_on = email.occurred_on
            e.sent_by = email.sent_by
            e.email_count = email.email_count
            e.emails_enqueued_at = email.emails_enqueued_at
            e.emails_requested_at = email.emails_requested_at
            e.created_at = email.created_at
            e.updated_at = email.updated_at
          end
        end

        petition.mailshots.each do |mailshot|
          p.mailshots.build do |m|
            m.subject = mailshot.subject
            m.body = mailshot.body
            m.sent_by = mailshot.sent_by
            m.created_at = mailshot.created_at
            m.updated_at = mailshot.updated_at
          end
        end

        petition.government_responses.reverse_each do |government_response|
          p.government_responses.build do |r|
            r.response_type = government_response.response_type
            r.email_count = government_response.email_count
            r.emails_requested_at = government_response.emails_requested_at
            r.emails_enqueued_at = government_response.emails_enqueued_at
            r.responded_on = government_response.responded_on
            r.summary = government_response.summary
            r.details = government_response.details
            r.created_at = government_response.created_at
            r.updated_at = government_response.updated_at
          end
        end

        if debate_outcome = petition.debate_outcome
          p.build_debate_outcome do |o|
            o.debated = debate_outcome.debated
            o.debated_on = debate_outcome.debated_on
            o.transcript_url = debate_outcome.transcript_url
            o.video_url = debate_outcome.video_url
            o.debate_pack_url = debate_outcome.debate_pack_url
            o.public_engagement_url = debate_outcome.public_engagement_url
            o.debate_summary_url = debate_outcome.debate_summary_url
            o.overview = debate_outcome.overview
            o.created_at = debate_outcome.created_at
            o.updated_at = debate_outcome.updated_at

            if debate_outcome.image.attached?
              debate_outcome.image.blob.tap do |blob|
                blob.open do |tempfile|
                  image_tempfile = Tempfile.new("debate_image")
                  File.open(image_tempfile.path, "wb") { |f| f.write(tempfile.read) }

                  o.image.attach(
                    io: image_tempfile,
                    filename: blob.filename,
                    content_type: blob.content_type
                  )
                end
              end
            end
          end
        end

        constituencies = petition.signatures_by_constituency
        unless constituencies.empty?
          p.signatures_by_constituency = Hash[constituencies.map { |c| [c.constituency_id, c.signature_count] }]
        end

        locations = petition.signatures_by_country
        unless locations.empty?
          p.signatures_by_country = Hash[locations.map { |l| [l.location_code, l.signature_count] }]
        end
      end

      ArchiveSignaturesJob.perform_later(petition, archived_petition)
    end
  ensure
    image_tempfile.close! if image_tempfile
  end

  private

  def parliament
    Parliament.instance
  end
end
