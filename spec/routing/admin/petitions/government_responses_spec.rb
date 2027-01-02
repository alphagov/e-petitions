require 'rails_helper'

RSpec.describe "routes for admin petition government responses", type: :routes, admin: true do
  it "doesn't route GET /admin/petitions/1/government-responses" do
    expect(get("/admin/petitions/1/government-responses")).not_to be_routable
  end

  it "routes GET /admin/petitions/1/government-responses/new to admin/government_responses#new" do
    expect(get("/admin/petitions/1/government-responses/new")).to route_to('admin/government_responses#new', petition_id: '1')
  end

  it "routes POST /admin/petitions/1/government-responses to admin/government_responses#create" do
    expect(post("/admin/petitions/1/government-responses")).to route_to('admin/government_responses#create', petition_id: '1')
  end

  it "doesn't route GET /admin/petitions/1/government-responses/2" do
    expect(get("/admin/petitions/1/government-responses/2")).not_to be_routable
  end

  it "routes GET /admin/petitions/1/government-responses/2/edit to admin/government_responses#edit" do
    expect(get("/admin/petitions/1/government-responses/2/edit")).to route_to('admin/government_responses#edit', petition_id: '1', id: '2')
  end

  it "routes PATCH /admin/petitions/1/government-responses/2 to admin/government_responses#update" do
    expect(patch("/admin/petitions/1/government-responses/2")).to route_to('admin/government_responses#update', petition_id: '1', id: '2')
  end

  it "routes DELETE /admin/petitions/1/government-responses/2 to admin/government_responses#destroy" do
    expect(delete("/admin/petitions/1/government-responses/2")).to route_to('admin/government_responses#destroy', petition_id: '1', id: '2')
  end

  it "routes GET /admin/archived/petitions/1/government-responses/new to admin/archived/government_responses#new" do
    expect(get("/admin/archived/petitions/1/government-responses/new")).to route_to('admin/archived/government_responses#new', petition_id: '1')
  end

  it "routes POST /admin/archived/petitions/1/government-responses to admin/archived/government_responses#create" do
    expect(post("/admin/archived/petitions/1/government-responses")).to route_to('admin/archived/government_responses#create', petition_id: '1')
  end

  it "routes GET /admin/archived/petitions/1/government-responses/2/edit to admin/archived/government_responses#edit" do
    expect(get("/admin/archived/petitions/1/government-responses/2/edit")).to route_to('admin/archived/government_responses#edit', petition_id: '1', id: '2')
  end

  it "routes PATCH /admin/archived/petitions/1/government-responses/2 to admin/archived/government_responses#update" do
    expect(patch("/admin/archived/petitions/1/government-responses/2")).to route_to('admin/archived/government_responses#update', petition_id: '1', id: '2')
  end

  it "routes DELETE /admin/archived/petitions/1/government-responses/2 to admin/archived/government_responses#destroy" do
    expect(delete("/admin/archived/petitions/1/government-responses/2")).to route_to('admin/archived/government_responses#destroy', petition_id: '1', id: '2')
  end
end
