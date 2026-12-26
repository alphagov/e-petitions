class Admin::Archived::GovernmentResponsesController < Admin::AdminController
  before_action :require_moderator
  before_action :fetch_petition
  before_action :build_government_response, only: [:new, :create]
  before_action :fetch_government_response, only: [:edit, :update, :destroy]

  def new
    render 'admin/archived/petitions/show'
  end

  def create
    if @government_response.update(government_response_params)
      if send_email_to_petitioners?
        schedule_email_petitioners_job
        message = :email_sent_overnight
      else
        message = :government_response_created
      end

      redirect_to admin_archived_petition_url(@petition), notice: message
    else
      render 'admin/archived/petitions/show'
    end
  end

  def edit
  end

  def update
    if @government_response.update(government_response_params)
      if send_email_to_petitioners?
        schedule_email_petitioners_job
        message = :email_sent_overnight
      else
        message = :government_response_updated
      end

      redirect_to admin_archived_petition_url(@petition), notice: message
    else
      render :edit
    end
  end

  def destroy
    if @government_response.destroy
      redirect_to new_admin_archived_petition_government_response_url(@petition), notice: :government_response_deleted
    else
      redirect_to new_admin_archived_petition_government_response_url(@petition), alert: :government_response_not_deleted
    end
  end

  private

  def fetch_petition
    @petition = ::Archived::Petition.moderated.find(params[:petition_id])
  end

  def build_government_response
    @government_response = @petition.government_responses.build
  end

  def fetch_government_response
    @government_response = @petition.government_responses.find(params[:id])
  end

  def government_response_params
    params.require(:archived_government_response).permit(*government_response_attributes).merge(additional_attributes)
  end

  def government_response_attributes
    %i[response_type responded_on summary details]
  end

  def additional_attributes
    if send_email_to_petitioners?
      { emails_requested_at: Time.current }
    else
      {}
    end
  end

  def schedule_email_petitioners_job
    ::Archived::EmailThresholdResponseJob.run_later_tonight(petition: @petition, response: @government_response)
  end

  def send_email_to_petitioners?
    params.key?(:save_and_email)
  end
end
