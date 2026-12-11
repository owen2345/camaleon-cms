# frozen_string_literal: true

# The draft save stores a draft buffer, the unsaved content of a post, with no validation. So it ran
# neither of the two content checks of the post save: the markup scan and the shortcode gate. An editor
# without the two permissions stored a script or a shortcode in a draft buffer, and the preview of the
# post then showed the script to an administrator. The draft save now runs both checks. It refuses such
# content and stores nothing.
RSpec.describe 'Security: content checks of a draft save', type: :request do
  include_context 'with the post editor'

  let(:script) { '<p>Intro</p><script>alert("draft")</script>' }
  let(:shortcode) { "<p>Intro</p>[data field='note']" }
  let(:embed) { '<iframe src="https://example.com/embed"></iframe><p>text</p>' }

  def message(key)
    I18n.t("camaleon_cms.admin.#{key}")
  end

  def create_draft(post: {})
    post "/admin/post_type/#{post_type.id}/drafts",
         params: { post_id: published_post.id, post: { title: 'Draft title' }.merge(post) }
  end

  def update_draft(draft, post: {})
    patch "/admin/post_type/#{post_type.id}/drafts/#{draft.id}", params: { post: { title: draft.title }.merge(post) }
  end

  # The draft buffers of the published post.
  def buffers
    post_type.posts.drafts.where(post_parent: published_post.id)
  end

  def refusals
    Array(response.parsed_body['error']).join(' ')
  end

  # A draft buffer of the editor that an earlier release stored with the content.
  def stored_buffer(content)
    create_draft(post: { content: '<p>text</p>' })
    buffers.first.tap { |draft| draft.update_column(:content, content) } # rubocop:disable Rails/SkipsModelValidations
  end

  def scripts_in_preview(draft)
    get "/#{published_post.slug}", params: { draft_id: draft.id }
    expect(response).to have_http_status(:ok)
    Nokogiri::HTML5.parse(response.body).css('script').map(&:text).grep(/alert\("draft"\)/)
  end

  describe 'an editor without the two content permissions' do
    before { sign_in_as(editor, site: current_site) }

    it 'is refused a draft with a script, and no draft buffer is stored' do
      create_draft(post: { content: script })

      expect(refusals).to include(message('post.message.content_rejected'))
      expect(buffers).to be_empty
    end

    it 'is refused a draft update with a script, and the preview of the buffer shows no script' do
      create_draft(post: { content: '<p>text</p>' })
      draft = buffers.first

      update_draft(draft, post: { content: script })

      expect(refusals).to include(message('post.message.content_rejected'))
      expect(draft.reload.content).to eq('<p>text</p>')
      sign_in_as(admin, site: current_site)
      expect(scripts_in_preview(draft)).to be_empty
    end

    it 'is refused a draft with a shortcode, and no draft buffer is stored' do
      create_draft(post: { content: shortcode })

      expect(refusals).to include(message('shortcodes.message.rejected'))
      expect(buffers).to be_empty
    end

    it 'is refused content over the size limit with the size message' do
      create_draft(post: { content: 'a' * (CamaleonCms::UnsafeMarkup::MAX_GATED_VALUE_BYTES + 1) })

      expect(refusals).to include(message('post.message.content_too_large'))
      expect(buffers).to be_empty
    end

    it 'stores a draft with allowed markup and a blank title' do
      create_draft(post: { title: '', content: '<p><b>text</b></p>' })

      expect(response.parsed_body['error']).to be_nil
      expect(buffers.first.content).to eq('<p><b>text</b></p>')
    end

    it 'stores a draft with square brackets that are no registered shortcode' do
      create_draft(post: { content: '<p>Price [in euros]</p>' })

      expect(response.parsed_body['error']).to be_nil
      expect(buffers.first.content).to eq('<p>Price [in euros]</p>')
    end

    it 'stores a draft with a shortcode when the role has the shortcode permission' do
      role = current_site.user_roles.find_by(slug: 'editor')
      role.set_meta("_manager_#{current_site.id}", { 'content_shortcodes' => 1 })

      create_draft(post: { content: shortcode })

      expect(response.parsed_body['error']).to be_nil
      expect(buffers.first.content).to eq(shortcode)
    end

    # The post save does not check content that it does not change. So an editor can work on a post
    # whose content an administrator stored with an embed.
    it 'stores a draft that holds the stored content of its post' do
      published_post.update_column(:content, embed) # rubocop:disable Rails/SkipsModelValidations

      create_draft(post: { title: 'New title', content: embed })

      expect(response.parsed_body['error']).to be_nil
      expect(buffers.first.content).to eq(embed)
    end

    it 'is refused a draft that changes the stored content of its post and keeps the embed' do
      published_post.update_column(:content, embed) # rubocop:disable Rails/SkipsModelValidations

      create_draft(post: { content: "#{embed}<p>more</p>" })

      expect(refusals).to include(message('post.message.content_rejected'))
      expect(buffers).to be_empty
    end

    it 'stores a draft update that changes only the title of an older buffer' do
      draft = stored_buffer(script)

      update_draft(draft, post: { title: 'New title', content: script })

      expect(response.parsed_body['error']).to be_nil
      expect(draft.reload).to have_attributes(title: 'New title', content: script)
    end
  end

  describe 'an administrator' do
    before { sign_in_as(admin, site: current_site) }

    it 'stores a draft with a script and a shortcode as written' do
      create_draft(post: { content: "#{script}#{shortcode}" })

      expect(response.parsed_body['error']).to be_nil
      expect(buffers.first.content).to eq("#{script}#{shortcode}")
    end
  end
end
