# frozen_string_literal: true

# The content scan admits each data-* attribute by the form of its name. TinyMCE 4 keeps its own
# state in data-mce-* attributes, and its save writes some of them back as real markup. The media
# plugin makes an element from data-mce-object, with its attributes from the data-mce-p-*
# attributes and its content from data-mce-html. The serializer writes data-mce-href, data-mce-src
# and data-mce-style as href, src and style. So an editor without post_content_unfiltered_html
# could store such attributes. A later save by an administrator in the text editor wrote them back
# as an event handler, a script or a javascript: link.
# TinyMCE also reads an attribute value with no quotes in another way than the HTML parser. It ends
# the value at a no-break space, and a quote in the value starts a quoted value. So it reads the
# rest as an attribute of its own.
# TinyMCE also reads a tag that the content ends inside of, which the HTML parser drops.
# TinyMCE also ends a start tag at another ">" than the HTML parser. It reads an end tag with
# attributes, and a DOCTYPE that is not in capitals, as text. So it reads a tag that the parser
# drops.
# TinyMCE and the HTML parser read a DOCTYPE in capitals to its ">". The scan read a tag inside of
# it, and a quote in that tag hid the tags after the DOCTYPE from the scan.
# TinyMCE also reads all ASCII letters and digits after "&#" as one numeric character reference,
# and takes the number at their start. So it reads "&#106q;avascript:" as "javascript:".
# TinyMCE also removes each U+FEFF from the markup at a save. So it stores "java", U+FEFF and
# "script:" as "javascript:".
# TinyMCE also reads "&ltimg;" in an attribute value as the text of an element, which starts with
# "<img". The HTML parser keeps "&ltimg;" in an attribute value as written.
RSpec.describe 'Security: TinyMCE internal attributes in stored content', type: :request do
  include_context 'with the post editor'

  let(:refusal) { ERB::Util.html_escape(I18n.t('camaleon_cms.admin.post.message.content_rejected')) }

  payloads = {
    'a media attribute that becomes an event handler' =>
      '<p><img data-mce-object="video" data-mce-p-onclick="x()" data-mce-p-src="a.mp4" src="/x.png" ' \
      'width="300" height="150"></p>',
    'a media placeholder that becomes a script element' =>
      '<p><img data-mce-object="script" data-mce-p-src="https://evil.test/x.js" src="/x.png"></p>',
    'media content that is escaped markup' =>
      '<p><img data-mce-object="video" data-mce-html="%3Cimg%20src%3Dx%20onerror%3Dalert%281%29%3E" ' \
      'src="/x.png"></p>',
    'a link address that replaces href' => '<p><a href="/safe" data-mce-href="javascript:alert(1)">link</a></p>',
    'an image address that replaces src' => '<p><img src="/x.png" data-mce-src="javascript:alert(1)"></p>',
    'a style that replaces style' => '<p style="color: red;" data-mce-style="position: fixed;">text</p>',
    'a name that the editor splits at a dot' =>
      '<p><a href="/safe" data-a.data-mce-href="javascript:alert(1)">link</a></p>',
    'an event handler that the editor reads after a dot' => '<p data-a.onmouseover="x()">text</p>',
    'a name in capital letters' => '<p><a href="/safe" DATA-MCE-HREF="javascript:alert(1)">link</a></p>',
    'a value with no quotes that the editor splits at a no-break space' =>
      "<p title=a#{0xA0.chr(Encoding::UTF_8)}onclick=x()>text</p>",
    'a value with no quotes that holds a quote' => '<p title=a"b>c" onclick="x()">text</p>',
    'a tag that the content ends inside of, after an end tag of the same name' =>
      %(</p><p title=' onclick="x()">text</p>),
    'a start tag that the editor ends inside a value in quotes' => '<p title="x"id=" onclick=x() >">text</p>',
    'an end tag with attributes that holds a tag' => '</p <p onclick=x()>>',
    'a DOCTYPE not in capitals that holds a tag' => '</p><!doctype <p onclick=x()>text',
    'a value that the editor splits, after a DOCTYPE that holds a quote' =>
      %(</p><!DOCTYPE <p title="><p title=a#{0xA0.chr(Encoding::UTF_8)}onclick=x()>text</p>">),
    'a numeric character reference that the editor reads as the start of a script URL' =>
      '<p><a href="&#106q;avascript:alert(1)">link</a></p>',
    'a numeric character reference that the editor reads as the start of a refused scheme' =>
      '<p><a href="&#109q;s-msdt:x">link</a></p>',
    'a U+FEFF character that the editor removes from a script scheme' =>
      '<p><a href="java&#65279;script:alert(1)">link</a></p>',
    'a U+FEFF character that the editor removes after a "<" in an attribute value' =>
      '<p><a title="&lt;&#65279;img src=x onerror=alert(1)&gt;">link</a></p>',
    'a named character reference that the editor reads as a "<" in an attribute value' =>
      '<p><a title="&ltimg; src=x onerror=alert(1)&gt;">link</a></p>'
  }

  context 'with an editor without post_content_unfiltered_html' do
    before { sign_in_as(editor, site: current_site) }

    payloads.each do |description, content|
      it "refuses post content with #{description}" do
        update_published_post(post: { content: content })

        expect(response.body).to include(refusal)
        expect(stored_post.content).not_to eq(content)
      end
    end

    it 'refuses a summary with a TinyMCE internal attribute' do
      update_published_post(meta: { summary: payloads.values.first })

      expect(response.body).to include(refusal)
      expect(stored_post.get_meta('summary')).to be_blank
    end

    it 'refuses an editor field value with a TinyMCE internal attribute' do
      group = CamaleonCms::CustomFieldGroup.create!(name: 'Extra', slug: 'extra', object_class: 'PostType_Post',
                                                    objectid: post_type.id, site: current_site.model)
      field = group.add_manual_field({ name: 'Body', slug: 'extra_body' }, { field_key: 'editor' })

      patch "/admin/post_type/#{post_type.id}/posts/#{published_post.id}", params: {
        post: { title: 'Changed title', content: 'body', status: 'published' },
        field_options: { '0' => { 'extra_body' => { 'id' => field.id.to_s,
                                                    'values' => { '0' => payloads.values.first } } } }
      }

      expect(flash[:error]).to include('not allowed')
      expect(stored_post.get_field_value('extra_body')).to be_blank
    end

    it 'stores content with other data attributes unchanged' do
      content = '<p data-toggle="tooltip" data-mce="x" data-mcetype="y" aria-label="hi">text</p>'

      update_published_post(post: { content: content })

      expect(stored_post.content).to eq(content)
    end
  end

  context 'with an administrator' do
    before { sign_in_as(admin, site: current_site) }

    it 'stores post content with TinyMCE internal attributes unchanged' do
      content = payloads.values.first

      update_published_post(post: { content: content })

      expect(stored_post.content).to eq(content)
    end
  end
end
