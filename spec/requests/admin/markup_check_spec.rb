# frozen_string_literal: true

# The save scan refuses nothing from a trusted role, such as an administrator. So a text editor value
# of such a role can hold markup that the scan refuses from other roles, and the author gets no sign
# of it. Before a save, the admin panel sends the text editor values of a form to the markup check.
# The check names each refused part of each value, and says which parts the stored value already
# holds. It stores nothing. A form names its record with a signed reference.
RSpec.describe 'Admin markup check', type: :request do
  include_context 'with the post editor'

  let(:iframe) { '<iframe src="https://example.com/embed"></iframe>' }
  let(:category) do
    post_type.add_custom_field_group({ name: 'Cat', slug: 'cat-check' }, 'Category')
             .add_manual_field({ name: 'Intro', slug: 'intro' }, { field_key: 'editor', multiple: true })
    post_type.categories.create!(name: 'Cat', slug: 'cat-check')
  end

  before { sign_in_as(admin, site: current_site) }

  # The reference that the form of `user` carries for a record.
  def reference_of(record, user: admin, site: current_site)
    CurrentRequest.user = user
    CurrentRequest.site = site
    CamaleonCms::MarkupCheck.reference(record)
  end

  def check(reference, content: nil, fields: nil)
    post '/admin/markup_check', params: { reference: reference, content: content, fields: fields }.compact
  end

  def check_content(content, record: published_post)
    check(reference_of(record), content: content)
  end

  def refused
    response.parsed_body['refused']
  end

  # A text of the check in English, the admin language of the site.
  def text(key, locale: :en, **values)
    I18n.t("camaleon_cms.admin.markup_check.#{key}", locale: locale, **values)
  end

  def part(kind, **names)
    text("parts.#{kind}", **names)
  end

  def store_content(content)
    published_post.update_column(:content, content) # rubocop:disable Rails/SkipsModelValidations
  end

  describe 'the comparison with the stored value' do
    it 'lists an added iframe element as a new part' do
      store_content('<p>text</p>')

      check_content("#{iframe}<p>text</p>")

      expect(response).to have_http_status(:ok)
      expect(refused).to eq([{ 'kind' => 'content', 'new' => [part(:element, element: 'iframe')], 'stored' => [],
                               'more' => nil }])
    end

    it 'lists a stored iframe element as a stored part, also when the content does not change' do
      store_content("#{iframe}<p>text</p>")

      check_content("#{iframe}<p>text</p>")

      expect(refused).to eq([{ 'kind' => 'content', 'new' => [], 'stored' => [part(:element, element: 'iframe')],
                               'more' => nil }])
    end

    it 'lists an added event handler as new and the stored iframe element as stored' do
      store_content("#{iframe}<p>text</p>")

      check_content("#{iframe}<p onclick=\"x()\">text</p>")

      expect(refused.first).to include('new' => [part(:attribute, name: 'onclick', element: 'p')],
                                       'stored' => [part(:element, element: 'iframe')])
    end

    it 'lists a second iframe element as a stored part and no new part' do
      store_content("#{iframe}<p>text</p>")

      check_content("#{iframe}#{iframe}<p>text</p>")

      expect(refused.first).to include('new' => [], 'stored' => [part(:element, element: 'iframe')])
    end

    it 'lists a CSS property that the save adds as a new part' do
      store_content('<p style="color: red">text</p>')

      check_content('<p style="color: red; position: fixed">text</p>')

      expect(refused.first).to include('new' => [part(:css_property, name: 'position')], 'stored' => [])
    end

    it 'lists no stored part that the new content does not hold' do
      store_content("#{iframe}<p>text</p>")

      check_content('<p onclick="x()">text</p>')

      expect(refused.first).to include('new' => [part(:attribute, name: 'onclick', element: 'p')], 'stored' => [])
    end

    it 'answers with no value for content that the scan accepts' do
      store_content("#{iframe}<p>text</p>")

      check_content('<p>new text</p>')

      expect(response).to have_http_status(:ok)
      expect(refused).to eq([])
    end

    it 'lists each refused part of a new post as a new part' do
      check_content("#{iframe}<p>text</p>", record: post_type.posts.new)

      expect(refused.first).to include('new' => [part(:element, element: 'iframe')], 'stored' => [])
    end

    it 'names a value over the size limit of the scan, also with no markup in it' do
      check_content('x' * (CamaleonCms::UnsafeMarkup::MAX_GATED_VALUE_BYTES + 1))

      expect(refused.first).to include('new' => [part(:too_large)])
    end

    it 'gives a name with a markup character as it is, in a JSON answer' do
      check_content('<p a<b="1">text</p>')

      expect(refused.first['new']).to eq([part(:attribute, name: 'a<b', element: 'p')])
      expect(response.media_type).to eq('application/json')
    end

    it 'lists 20 refused parts of a value, the new parts first, and then the number of the others' do
      store_content('<p a1="x">text</p>')
      attributes = (1..25).map { |number| "a#{number}=\"x\"" }.join(' ')

      check_content("<p #{attributes}>text</p>")

      listed = refused.first
      expect(listed['new'].size).to eq(20)
      expect(listed['stored']).to eq([])
      expect(listed['more']).to eq(text(:more_parts, count: 5))
    end
  end

  describe 'a custom field of the editor kind' do
    before { category.set_field_value('intro', ['<p>one</p>', "#{iframe}<p>two</p>"]) }

    def check_intro(*values)
      check(reference_of(category), fields: { intro: values })
    end

    it 'compares all new values of the field with all stored values' do
      check_intro("#{iframe}<p>one</p>", '<p onclick="x()">two</p>', '<p>three</p>')

      expect(refused).to eq([{ 'kind' => 'field', 'slug' => 'intro',
                               'new' => [part(:attribute, name: 'onclick', element: 'p')],
                               'stored' => [part(:element, element: 'iframe')], 'more' => nil }])
    end

    it 'answers with no value when no new value of the field holds a refused part' do
      check_intro('<p>one</p>', '<p>two</p>')

      expect(refused).to eq([])
    end

    it 'reads one value that the request sends as text, not as a list' do
      check(reference_of(category), fields: { intro: '<p onclick="x()">one</p>' })

      expect(refused.first).to include('slug' => 'intro', 'new' => [part(:attribute, name: 'onclick', element: 'p')])
    end

    it 'names the markup in a member of a value that is JSON, as the save scan reads such a value' do
      check_intro({ note: '<script>x()</script>' }.to_json)

      expect(refused.first['new']).to include(part(:element, element: 'script'))
    end

    it 'does not compare a field with the slug content with the content of a post' do
      post_type.add_field({ 'name' => 'Content', 'slug' => 'content' }, { 'field_key' => 'editor' })
      store_content("#{iframe}<p>text</p>")

      check(reference_of(published_post), content: '<p>text</p>', fields: { content: ["#{iframe}<p>field</p>"] })

      expect(refused).to eq([{ 'kind' => 'field', 'slug' => 'content', 'new' => [part(:element, element: 'iframe')],
                               'stored' => [], 'more' => nil }])
    end
  end

  describe 'the signed reference' do
    def expect_refusal(status = :forbidden)
      expect(response).to have_http_status(status)
      expect(response.parsed_body.keys).to eq(['error'])
    end

    it 'gives a form no reference for a role that the save scan does not trust for the record' do
      expect(reference_of(published_post, user: contributor)).to be_nil
      expect(reference_of(published_post, user: editor)).to be_nil
      expect(reference_of(published_post)).to be_present
    end

    it 'gives a reference to a holder of post_content_unfiltered_html for a post of the post type' do
      current_site.user_roles.find_by(slug: 'editor')
                  .set_meta("_post_type_#{current_site.id}", edit: [post_type.id],
                                                             post_content_unfiltered_html: [post_type.id])

      expect(reference_of(published_post, user: editor)).to be_present
      expect(reference_of(category, user: editor)).to be_nil
    end

    it 'answers a request with no reference with an error and no names' do
      check(nil, content: iframe)

      expect_refusal
    end

    it 'answers a changed reference with an error and no names' do
      reference = reference_of(published_post)

      check(reference.sub(/\A./) { |first| first == 'A' ? 'B' : 'A' }, content: iframe)

      expect_refusal
    end

    it 'answers a reference that is no text with an error and no names' do
      post '/admin/markup_check', params: { reference: { '0' => reference_of(published_post) }, content: iframe }

      expect_refusal
    end

    it 'answers the reference of the form of another user with an error and no names' do
      check(reference_of(published_post, user: create(:user_admin, site: current_site)), content: iframe)

      expect_refusal
    end

    it 'answers the reference of the form of another site with an error and no names' do
      other = CamaleonCms::Site.create!(name: 'Other', slug: 'other-markup-check', taxonomy: 'site')

      check(reference_of(published_post, site: other), content: iframe)

      expect_refusal
    end

    it 'answers the reference of a record that does not exist any more with an error and no names' do
      reference = reference_of(category)
      category.destroy

      check(reference, fields: { intro: [iframe] })

      expect_refusal(:not_found)
    end

    it 'answers a role that lost its permission after the form loaded' do
      role = current_site.user_roles.find_by(slug: 'editor')
      role.set_meta("_post_type_#{current_site.id}", edit: [post_type.id],
                                                     post_content_unfiltered_html: [post_type.id])
      reference = reference_of(published_post, user: editor)
      role.set_meta("_post_type_#{current_site.id}", edit: [post_type.id])
      sign_in_as(editor, site: current_site)

      check(reference, content: iframe)

      expect(refused.first).to include('new' => [part(:element, element: 'iframe')])
    end

    it 'stores nothing' do
      category.set_field_value('intro', ['<p>one</p>'])
      store_content('<p>text</p>')
      stored = lambda do
        [stored_post.attributes, category.reload.get_field_values('intro'), CamaleonCms::Post.count,
         CamaleonCms::CustomFieldsRelationship.count]
      end

      expect do
        check_content("#{iframe}<p>new</p>")
        check(reference_of(category), fields: { intro: [iframe] })
      end.not_to(change { stored.call })
    end
  end

  describe 'a draft buffer' do
    # The draft buffer that the post editor stores for the published post.
    def draft_buffer(content)
      post "/admin/post_type/#{post_type.id}/drafts",
           params: { post_id: published_post.id, post: { title: 'Draft title', content: content } }
      post_type.posts.drafts.find_by!(post_parent: published_post.id)
    end

    it 'gets the reference of its post' do
      store_content('<p>text</p>')
      buffer = draft_buffer("#{iframe}<p>text</p>")

      expect(reference_of(buffer)).to eq(reference_of(published_post))
    end

    it 'compares its content with the stored content of its post' do
      store_content('<p>text</p>')
      buffer = draft_buffer("#{iframe}<p>text</p>")

      check_content("#{iframe}<p>text</p>", record: buffer)

      expect(refused.first).to include('new' => [part(:element, element: 'iframe')], 'stored' => [])
    end
  end

  describe 'the data attributes of a form' do
    let(:edit_post_path) { "/admin/post_type/#{post_type.id}/posts/#{published_post.id}/edit" }
    let(:new_post_path) { "/admin/post_type/#{post_type.id}/posts/new" }

    def textareas(path)
      get path
      expect(response).to have_http_status(:ok)
      Nokogiri::HTML5.parse(response.body).css('textarea')
    end

    def content_textarea(path)
      textareas(path).find { |textarea| textarea['id'] == 'post_content' }
    end

    it 'puts the reference, the address of the check and the texts on the content textarea of an administrator' do
      textarea = content_textarea(edit_post_path)

      expect(textarea['data-cama-markup-check']).to eq(reference_of(published_post))
      expect(textarea['data-cama-markup-check-url']).to eq('/admin/markup_check')
      expect(textarea['data-cama-markup-check-field']).to be_nil
      expect(JSON.parse(textarea['data-cama-markup-check-texts']))
        .to include('confirm_title' => text(:confirm_title), 'save_anyway' => text(:save_anyway),
                    'back_to_editor' => text(:back_to_editor), 'warning_title' => text(:warning_title),
                    'try_again' => text(:try_again))
    end

    it 'puts a reference on the content textarea of a new post' do
      expect(content_textarea(new_post_path)['data-cama-markup-check']).to eq(reference_of(post_type.posts.new))
    end

    it 'puts the slug of the custom field on the textarea of an editor field' do
      path = "/admin/post_type/#{post_type.id}/categories/#{category.id}/edit"

      textarea = textareas(path).find { |field| field['name'] == 'field_options[intro][values][]' }

      expect(textarea['data-cama-markup-check']).to eq(reference_of(category))
      expect(textarea['data-cama-markup-check-field']).to eq('intro')
      expect(textarea['data-cama-markup-check-url']).to eq('/admin/markup_check')
    end

    it 'puts the data attributes on no other textarea of the post form' do
      marked = textareas(edit_post_path).select { |textarea| textarea['data-cama-markup-check'] }

      expect(marked.pluck('id')).to eq(['post_content'])
    end

    it 'gives the texts in the admin language of the site' do
      current_site.set_admin_language('es')

      texts = JSON.parse(content_textarea(edit_post_path)['data-cama-markup-check-texts'])

      expect(texts['save_anyway']).to eq(text(:save_anyway, locale: :es))
    ensure
      I18n.locale = I18n.default_locale
    end

    it 'puts no data attribute on the form of a role that the save scan does not trust' do
      current_site.user_roles.find_by(slug: 'editor')
                  .set_meta("_post_type_#{current_site.id}", edit: [post_type.id], create: [post_type.id],
                                                             edit_other: [post_type.id])
      sign_in_as(editor, site: current_site)

      [edit_post_path, new_post_path].each do |path|
        textarea = content_textarea(path)

        expect(textarea).to be_present
        expect(textarea.attribute_nodes.map(&:name).grep(/cama-markup-check/)).to eq([]), path
      end
    end

    it 'accepts the reference of the form in the check' do
      check(content_textarea(edit_post_path)['data-cama-markup-check'], content: "#{iframe}<p>text</p>")

      expect(refused.first).to include('kind' => 'content', 'new' => [part(:element, element: 'iframe')])
    end
  end

  describe 'the texts of the answer' do
    # An admin request sets the language of the process, and no later code of the example sets it back.
    after { I18n.locale = I18n.default_locale }

    it 'gives each text in the admin language of the site' do
      current_site.set_admin_language('es')
      spanish = text('parts.element', locale: :es, element: 'iframe')

      check_content("#{iframe}<p>text</p>")

      expect(refused.first['new']).to eq([spanish])
      expect(spanish).not_to eq(part(:element, element: 'iframe'))
    end

    it 'gives the English text in an admin language with no text of the check' do
      current_site.set_admin_language('ja')

      check_content("#{iframe}<p>text</p>")

      expect(refused.first['new']).to eq([part(:element, element: 'iframe')])
    end

    it 'gives the text of an error in the admin language of the site' do
      current_site.set_admin_language('es')

      check(nil, content: iframe)

      expect(response.parsed_body['error']).to eq(text(:invalid_reference, locale: :es))
    end
  end
end
