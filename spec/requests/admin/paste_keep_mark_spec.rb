# frozen_string_literal: true

# Before a paste with markup that can run, a text editor asks the author. The dialog has a keep
# button only for a role that the save scan lets store such markup in the field. The page tells the
# editor: an element around the field has the data-cama-paste-keep attribute, or the admin layout
# sets tinymce_global_settings.paste_keep for an administrator.
RSpec.describe 'The keep mark of the paste dialog', type: :request do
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

    it 'marks both for a role with post_content_unfiltered_html for the post type' do
      grant(%w[edit create post_content_unfiltered_html])

      new_post_form

      expect(content_group['data-cama-paste-keep']).to eq('true')
      expect(field_group_panel['data-cama-paste-keep']).to eq('true')
      expect(layout_value).to eq('paste_keep: false')
    end

    it 'marks neither for a role without that permission' do
      grant(%w[edit create])

      new_post_form

      expect(content_group.key?('data-cama-paste-keep')).to be(false)
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
      expect(layout_value).to eq('paste_keep: false')
    end

    # The save scan of a post field value does not trust the settings permission.
    it 'marks neither for a role with only the settings permission' do
      grant(%w[edit create], %w[settings])

      new_post_form

      expect(content_group.key?('data-cama-paste-keep')).to be(false)
      expect(field_group_panel.key?('data-cama-paste-keep')).to be(false)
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
  end
end
