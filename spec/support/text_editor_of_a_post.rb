# frozen_string_literal: true

# The content editor of a new post, for the feature specs of the text editor. The context gives the
# site, the post type, a role with the name Writer and a user with that role.
RSpec.shared_context 'with the content editor of a post' do
  let(:site) { CamaleonCms::Site.first }
  let(:post_type_id) { site.post_types.where(slug: :post).pick(:id) }
  let(:role) { site.user_roles.create!(name: 'Writer', slug: 'text_editor_writer') }
  let(:writer) { create(:user, role: role.slug, site: site) }

  def wait_until(seconds = 10)
    Timeout.timeout(seconds) { sleep(0.1) until yield }
  end

  def wait_for_editor(id = 'post_content')
    wait_until do
      page.evaluate_script('!!(window.tinymce && tinymce.get(arguments[0]) && tinymce.get(arguments[0]).initialized)',
                           id)
    end
  end

  def open_editor_as(username = 'admin', password = 'admin123')
    admin_sign_in(username, password)
    visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/posts/new"
    wait_for_editor
  end

  # Opens the editor as the writer. The role gets the edit and create permissions for the post type,
  # and each permission of the arguments.
  def open_editor_as_writer(*permissions)
    role.set_meta("_post_type_#{site.id}", %w[edit create].concat(permissions).index_with { [post_type_id] })
    open_editor_as(writer.username, '12345678')
  end

  # The content that the editor returns after it gets the markup: what a save stores.
  def through_the_editor(content, editor: 'post_content')
    page.evaluate_script(<<~JS, content, editor)
      (function (markup, id) {
        var editor = tinymce.get(id);
        editor.setContent(markup);
        return editor.getContent();
      })(arguments[0], arguments[1])
    JS
  end
end
