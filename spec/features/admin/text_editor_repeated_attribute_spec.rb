# frozen_string_literal: true

# An element can have two attributes with one name, such as two style attributes. The HTML parser
# keeps the first one, so a page shows the first one, and the save scan reads only the first one.
# TinyMCE kept the last style, href and src instead. So a save by an administrator in a text editor
# stored a value that the scan did not read.
RSpec.describe 'Two attributes with one name in the text editor of a post', :js do
  let(:post_type_id) { CamaleonCms::Site.first.post_types.where(slug: :post).pick(:id) }

  def wait_until(seconds = 10)
    Timeout.timeout(seconds) { sleep(0.1) until yield }
  end

  def open_editor
    admin_sign_in
    visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/posts/new"
    wait_until { page.evaluate_script(<<~JS) }
      (function () {
        var editor = window.tinymce && tinymce.get('post_content');
        return !!(editor && editor.initialized);
      })()
    JS
  end

  def round_trip(html)
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent(#{html.to_json});
        return editor.getContent();
      })()
    JS
  end

  before { open_editor }

  it 'keeps the first of two style attributes' do
    expect(round_trip('<p style="color: red;" style="position: fixed; top: 0; left: 0;">t</p>'))
      .to eq('<p style="color: red;">t</p>')
  end

  it 'keeps the first style attribute when the second one is in capital letters' do
    expect(round_trip('<p style="color: red;" STYLE="position: absolute;">t</p>'))
      .to eq('<p style="color: red;">t</p>')
  end

  # The editor loads the image of the first src attribute, so that address is a file of the dummy app.
  it 'keeps the first of two href attributes and of two src attributes' do
    expect(round_trip('<p><a href="/safe" href="/other">l</a></p>')).to eq('<p><a href="/safe">l</a></p>')
    expect(round_trip('<p><img src="/favicon.ico" src="/other.ico" alt="a" /></p>'))
      .to eq('<p><img src="/favicon.ico" alt="a" /></p>')
  end

  it 'returns an element with no such attributes as written' do
    content = '<p style="color: red;" title="a"><a href="/safe" title="b">l</a></p>'

    expect(round_trip(content)).to eq(content)
  end
end
