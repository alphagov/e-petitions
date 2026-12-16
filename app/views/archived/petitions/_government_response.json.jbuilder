json.status response.response_type || "original"
json.responded_on api_date_format(response.responded_on)
json.summary response.summary
json.details markdown_to_text(response.details)
json.created_at api_date_format(response.created_at)
json.updated_at api_date_format(response.updated_at)
