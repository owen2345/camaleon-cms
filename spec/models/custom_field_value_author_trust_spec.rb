# frozen_string_literal: true

# The save scan trusts some authors for the custom field values of a record. One class method says
# if it trusts the author of the current request, and the validation of a value calls that method.
RSpec.describe CamaleonCms::CustomFieldsRelationship, type: :model do
  let(:post_type) { installed_post_type }
  let(:site) { post_type.site }
  let(:post) { create(:post, post_type: post_type) }
  let(:category) { post_type.categories.create!(name: 'Cat', slug: 'cat-author-trust') }
  let(:theme) { site.decorate.get_theme }
  let(:role) { site.user_roles.create!(name: 'Manager', slug: 'trust_mgr') }
  let(:manager) { create(:user, role: role.slug, site: site) }

  def as_user(user)
    CurrentRequest.user = user
    CurrentRequest.site = site
  end

  def grant(*permissions)
    role.set_meta("_manager_#{site.id}", permissions.index_with(1))
    as_user(manager)
  end

  def trusted_for?(record)
    described_class.author_trusted_for_values_of?(record)
  end

  after do
    CurrentRequest.user = nil
    CurrentRequest.site = nil
  end

  describe '.author_trusted_for_values_of?' do
    it 'trusts no author without a request context' do
      expect(trusted_for?(post)).to be(false)
      expect(trusted_for?(site)).to be(false)
    end

    it 'trusts no author when the request has a user and no site' do
      CurrentRequest.user = create(:user, role: 'admin', site: site)

      expect(trusted_for?(post)).to be(false)
    end

    it 'trusts an administrator for each record, and for no record' do
      other = CamaleonCms::Site.create!(name: 'Other', slug: 'other-author-trust', taxonomy: 'site')
      as_user(create(:user, role: 'admin', site: site))

      [post, category, site, theme, other, nil].each do |record|
        expect(trusted_for?(record)).to be(true), record.class.name
      end
    end

    it 'does not trust a contributor for a post or a category' do
      as_user(create(:user, role: 'contributor', site: site))

      expect(trusted_for?(post)).to be(false)
      expect(trusted_for?(category)).to be(false)
    end

    it 'trusts a holder of post_content_unfiltered_html only for a post of the post type' do
      other_type = site.post_types.create!(name: 'Books', slug: 'books-author-trust')
      role.set_meta("_post_type_#{site.id}", edit: [post_type.id], post_content_unfiltered_html: [post_type.id])
      as_user(manager)

      expect(trusted_for?(post)).to be(true)
      expect(trusted_for?(post_type.posts.new)).to be(true)
      expect(trusted_for?(other_type.posts.new)).to be(false)
      expect(trusted_for?(CamaleonCms::Post.new)).to be(false)
      expect(trusted_for?(category)).to be(false)
    end

    %w[settings custom_fields].each do |permission|
      it "trusts a holder of #{permission} for each record of the site except a post" do
        grant(permission)

        [site, theme, category, post_type, manager].each do |record|
          expect(trusted_for?(record)).to be(true), record.class.name
        end
        expect(trusted_for?(post)).to be(false)
        expect(trusted_for?(nil)).to be(false)
      end
    end

    it 'trusts a holder of theme_settings only for a theme of the site' do
      grant('theme_settings')

      expect(trusted_for?(theme)).to be(true)
      expect(trusted_for?(site)).to be(false)
      expect(trusted_for?(category)).to be(false)
    end

    it 'does not trust a holder of settings and theme_settings for another site or its theme' do
      other = CamaleonCms::Site.create!(name: 'Other', slug: 'other-author-trust', taxonomy: 'site')
      grant('settings', 'theme_settings')

      expect(trusted_for?(other)).to be(false)
      expect(trusted_for?(other.get_theme)).to be(false)
    end
  end
end
