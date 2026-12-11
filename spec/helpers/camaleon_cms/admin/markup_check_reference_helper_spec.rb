# frozen_string_literal: true

# A form with a text editor names its record to the markup check with a signed reference. The helper
# gives that reference only to a role that the save scan trusts for the record.
RSpec.describe CamaleonCms::Admin::ApplicationHelper do
  let(:admin_helper) do
    Class.new do
      include CamaleonCms::Admin::ApplicationHelper
    end.new
  end
  let(:post_type) { installed_post_type }
  let(:site) { post_type.site }
  let(:post) { create(:post, post_type: post_type) }

  def as_user(role)
    CurrentRequest.user = create(:user, role: role, site: site)
    CurrentRequest.site = site
  end

  after do
    CurrentRequest.user = nil
    CurrentRequest.site = nil
  end

  describe '#cama_markup_check_reference' do
    it 'gives an administrator the reference of the markup check for a record' do
      as_user('admin')

      reference = admin_helper.cama_markup_check_reference(post)

      expect(reference).to be_present
      expect(reference).to eq(CamaleonCms::MarkupCheck.reference(post))
    end

    it 'gives the reference of the model for a decorated record' do
      as_user('admin')

      expect(admin_helper.cama_markup_check_reference(post.decorate)).to eq(CamaleonCms::MarkupCheck.reference(post))
    end

    it 'gives a reference for a new record' do
      as_user('admin')

      expect(admin_helper.cama_markup_check_reference(post_type.posts.new)).to be_present
    end

    it 'gives no reference to a role that the save scan does not trust for the record' do
      as_user('contributor')

      expect(admin_helper.cama_markup_check_reference(post)).to be_nil
    end

    it 'gives no reference without a request context, and none for no record' do
      expect(admin_helper.cama_markup_check_reference(post)).to be_nil

      as_user('admin')

      expect(admin_helper.cama_markup_check_reference(nil)).to be_nil
    end
  end
end
