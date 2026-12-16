# frozen_string_literal: true

# Before a paste with markup that can run, a text editor asks the author. The dialog box has a keep
# button only for a role that the save scan lets store such markup in the field. The page tells the
# editor: an element around the field has the data-cama-paste-keep attribute, or the admin layout
# sets tinymce_global_settings.paste_keep for an administrator.
RSpec.describe 'The keep mark of the paste dialog box', type: :request do
  init_site

  let(:current_site) { Cama::Site.first.decorate }
  let(:post_type) { current_site.post_types.find_by(slug: 'post') }
  let(:role) { current_site.user_roles.create!(name: 'Writer', slug: 'paste_writer') }
  let(:user) do
    create(:user, role: role.slug, site: current_site, password: 'longenough1', password_confirmation: 'longenough1')
  end
  let(:category) { post_type.categories.create!(name: 'Cat', slug: 'cat-paste') }

  before do
    post_type.add_custom_field_group({ name: 'Extra', slug: 'post-paste-extra' }, 'Post')
             .add_manual_field({ name: 'Body', slug: 'paste_body' }, { field_key: 'editor' })
    post_type.add_custom_field_group({ name: 'Cat extra', slug: 'cat-paste-extra' }, 'Category')
             .add_manual_field({ name: 'Cat body', slug: 'cat_paste_body' }, { field_key: 'editor' })
  end

  def grant(post_type_permissions, manager_permissions = [])
    role.set_meta("_post_type_#{current_site.id}", post_type_permissions.index_with { [post_type.id] })
    role.set_meta("_manager_#{current_site.id}", manager_permissions.index_with(1))
    sign_in_as(user, site: current_site)
  end

  def sign_in_admin
    sign_in_as(CamaleonCms::User.find_by!(username: 'admin'), site: current_site)
  end

  def page_html
    Nokogiri::HTML5(response.body)
  end

  # The element around the content field of the post form.
  def content_group
    page_html.at_css('#post_content').parent
  end

  # The value that the admin layout gives to each text editor of the page.
  def layout_value
    response.body[/paste_keep: \w+/]
  end

  def field_group_panel
    page_html.at_css('.c-field-group')
  end

  def new_post_form
    get "/admin/post_type/#{post_type.id}/posts/new"
    expect(response).to have_http_status(:ok)
  end

  def category_form
    get "/admin/post_type/#{post_type.id}/categories/#{category.id}/edit"
    expect(response).to have_http_status(:ok)
  end

  describe 'the post form' do
    it 'marks the content field and the custom field groups for an administrator' do
      sign_in_admin

      new_post_form

      expect(content_group['data-cama-paste-keep']).to eq('true')
      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
      expect(layout_value).to eq('paste_keep: true')
    end

    it 'marks the content field and the custom field groups for a role with post_content_unfiltered_html' do
      grant(%w[edit create post_content_unfiltered_html])

      new_post_form

      expect(content_group['data-cama-paste-keep']).to eq('true')
      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
      expect(layout_value).to eq('paste_keep: false')
    end

    it 'marks no field for a role without post_content_unfiltered_html' do
      grant(%w[edit create])

      new_post_form

      expect(content_group.key?('data-cama-paste-keep')).to be(false)
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
      expect(layout_value).to eq('paste_keep: false')
    end

    # The save scan of a post field value does not trust the settings permission.
    it 'marks no field for a role with only the settings permission' do
      grant(%w[edit create], %w[settings])

      new_post_form

      expect(content_group.key?('data-cama-paste-keep')).to be(false)
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
    end

    # The form asks for the content field and for the custom field groups.
    it 'asks the trust question one time for the record of the form' do
      sign_in_admin
      expect(CamaleonCms::CustomFieldsRelationship).to receive(:trusts_request_author?).once.and_call_original

      new_post_form

      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
    end

    it 'marks the form of a saved post as the form of a new post' do
      grant(%w[edit create post_content_unfiltered_html])
      saved = create(:post, post_type: post_type, owner: user)

      get "/admin/post_type/#{post_type.id}/posts/#{saved.id}/edit"

      expect(response).to have_http_status(:ok)
      expect(content_group['data-cama-paste-keep']).to eq('true')
      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
    end
  end

  describe 'the custom field groups of a category' do
    it 'marks the groups for a role with the settings permission' do
      grant(%w[manage_categories], %w[settings])

      category_form

      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
    end

    # The save scan of a category field value does not trust the permission of the post content.
    it 'does not mark the groups for a role with post_content_unfiltered_html' do
      grant(%w[manage_categories post_content_unfiltered_html])

      category_form

      expect(field_group_panel).to be_present
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
    end

    it 'marks the groups for a role with the custom_fields permission' do
      grant(%w[manage_categories], %w[custom_fields])

      category_form

      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
    end
  end

  describe 'the helper that asks if the save scan trusts the user' do
    let(:administrator) { CamaleonCms::User.find_by!(username: 'admin') }

    it 'asks no trust question on the form of a category with no field group' do
      CamaleonCms::CustomFieldGroup.where(slug: 'cat-paste-extra').destroy_all
      sign_in_admin
      expect(CamaleonCms::CustomFieldsRelationship).not_to receive(:trusts_request_author?)

      category_form

      expect(field_group_panel).to be_nil
    end

    it 'asks one trust question for two categories, which have the same trust rule' do
      other = post_type.categories.create!(name: 'Other', slug: 'cat-paste-other')
      view = Object.new.extend(CamaleonCms::Admin::CustomFieldsHelper)
      CurrentRequest.user = administrator
      CurrentRequest.site = current_site.object
      expect(CamaleonCms::CustomFieldsRelationship).to receive(:trusts_request_author?).once.and_call_original

      expect([category, other].map { |record| view.cama_paste_keep?(record) }).to eq([true, true])
    ensure
      CurrentRequest.reset
    end

    # The settings permission gives trust for a category, and not for a post.
    it 'asks one trust question for each trust rule' do
      grant(%w[edit create manage_categories], %w[settings])
      saved = create(:post, post_type: post_type, owner: user)
      view = Object.new.extend(CamaleonCms::Admin::CustomFieldsHelper)
      CurrentRequest.user = user
      CurrentRequest.site = current_site.object
      expect(CamaleonCms::CustomFieldsRelationship).to receive(:trusts_request_author?).twice.and_call_original

      expect([category, saved, category].map { |record| view.cama_paste_keep?(record) }).to eq([true, false, true])
    ensure
      CurrentRequest.reset
    end
  end

  describe 'the post form of another post type' do
    let(:page_type) { current_site.post_types.find_by(slug: 'page') }

    # The permission holds for one post type.
    it 'does not mark the content field for a role with post_content_unfiltered_html for another post type' do
      both = [post_type.id, page_type.id]
      role.set_meta("_post_type_#{current_site.id}",
                    { 'edit' => both, 'create' => both, 'post_content_unfiltered_html' => [post_type.id] })
      sign_in_as(user, site: current_site)

      get "/admin/post_type/#{page_type.id}/posts/new"

      expect(response).to have_http_status(:ok)
      expect(content_group.key?('data-cama-paste-keep')).to be(false)
    end
  end

  # The post form asks for the field groups of the chosen categories with an Ajax request.
  describe 'the Ajax render of the custom field groups of a post' do
    def field_groups_of_a_new_post
      get '/admin/settings/custom_fields/list', params: { post_type: post_type.id }
      expect(response).to have_http_status(:ok)
    end

    it 'marks the groups for a role with post_content_unfiltered_html for the post type' do
      grant(%w[edit create post_content_unfiltered_html])

      field_groups_of_a_new_post

      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
    end

    it 'marks no group for a role without post_content_unfiltered_html' do
      grant(%w[edit create])

      field_groups_of_a_new_post

      expect(field_group_panel).to be_present
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
    end

    # With post_id, the action gives the partial a decorated post. The helper must read the post in
    # it, or the rule of the post type does not decide.
    it 'marks the groups of a saved post for a role with post_content_unfiltered_html' do
      grant(%w[edit create post_content_unfiltered_html])
      saved = create(:post, post_type: post_type, owner: user)

      get '/admin/settings/custom_fields/list', params: { post_type: post_type.id, post_id: saved.id }

      expect(response).to have_http_status(:ok)
      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
    end

    it 'marks no group of a saved post for a role with only the settings permission' do
      grant(%w[edit create], %w[settings])
      saved = create(:post, post_type: post_type, owner: user)

      get '/admin/settings/custom_fields/list', params: { post_type: post_type.id, post_id: saved.id }

      expect(response).to have_http_status(:ok)
      expect(field_group_panel).to be_present
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
    end
  end

  # These two forms give the helper a decorated record. The rule of the theme needs the record in
  # it. The rule of the site is the same for both.
  describe 'the custom field groups of the site and of the theme' do
    before do
      current_site.custom_field_groups
                  .create!(name: 'Site', slug: '_site-paste', object_class: 'Site', objectid: current_site.id)
                  .add_manual_field({ 'name' => 'Footer', 'slug' => 'site_paste_footer' }, { 'field_key' => 'editor' })
      current_site.get_theme.add_field_group({ name: 'Theme', slug: '_theme-paste' })
                  .add_manual_field({ name: 'Footer', slug: 'theme_paste_footer' }, { field_key: 'editor' })
    end

    def group_panel(slug)
      group = CamaleonCms::CustomFieldGroup.find_by!(slug: slug)
      page_html.at_css("#custom_field_group_#{group.id}")
    end

    it 'marks the groups of the site form for a role with the settings permission' do
      grant([], %w[settings])

      get '/admin/settings/site'

      expect(response).to have_http_status(:ok)
      expect(group_panel('_site-paste')['data-cama-paste-keep']).to eq('true')
    end

    it 'marks the groups of the theme form for a role with the theme_settings permission' do
      grant([], %w[theme_settings])

      get '/admin/settings/theme'

      expect(response).to have_http_status(:ok)
      expect(group_panel('_theme-paste')['data-cama-paste-keep']).to eq('true')
    end
  end

  # The form of a record still shows when the question for the trust stops with an error.
  it 'marks no field and shows the form after an error of the trust question' do
    allow(CamaleonCms::CustomFieldsRelationship).to receive(:trusts_request_author?).and_raise(StandardError)
    sign_in_admin

    new_post_form

    expect(content_group.key?('data-cama-paste-keep')).to be(false)
    expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
  end
end
