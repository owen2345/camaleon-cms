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

  def wait_for_content_editor
    wait_until { page.evaluate_script(<<~JS) }
      (function () {
        var editor = window.tinymce && tinymce.get('post_content');
        return !!(editor && editor.initialized);
      })()
    JS
  end

  def open_editor
    admin_sign_in
    visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/posts/new"
    wait_for_content_editor
  end

  # Creates the content editor again with the settings that a page gives.
  def start_editor_again(settings_js)
    page.execute_script(<<~JS)
      tinymce.get('post_content').remove();
      var settings = cama_get_tinymce_settings({ selector: '#post_content' });
      #{settings_js}
      tinymce.init(settings);
    JS
    wait_for_content_editor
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

  # Puts the caret after the "a" of a paragraph, and inserts the markup there as a command does.
  def insert_in_paragraph(html)
    page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>abc</p>');
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        editor.insertContent(#{html.to_json});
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

  # A paragraph or a div is not valid at a caret in a paragraph. TinyMCE runs no filter on the first
  # parse of such markup, and its serializer wrote the last attribute of each name.
  it 'keeps the first of two style attributes of a paragraph that a command inserts in a paragraph' do
    expect(insert_in_paragraph('<p style="color: red;" style="position: fixed; top: 0;">t</p>'))
      .to eq(%(<p>a</p>\n<p style="color: red;">t</p>\n<p>bc</p>))
  end

  it 'keeps the first of two href attributes in a div that a command inserts in a paragraph' do
    expect(insert_in_paragraph('<div><a href="/safe" href="/other">l</a></div>'))
      .to eq(%(<p>a</p>\n<div><a href="/safe">l</a></div>\n<p>bc</p>))
  end

  # A schema can admit an element by a pattern, such as "*[*]". The schema then does not hold the
  # name of that element. The filter gets the name from the markup of each parse.
  it 'keeps the first of two attributes of an element that the schema admits by a pattern' do
    start_editor_again("settings.valid_elements = '*[*]';")

    expect(round_trip('<h2 style="color: red;" style="position: fixed; top: 0;">t</h2>'))
      .to eq('<h2 style="color: red;">t</h2>')
    expect(round_trip('<my-el style="color: red;" style="position: fixed;">t</my-el>'))
      .to include('<my-el style="color: red;">t</my-el>')
  end

  # The media plugin makes a placeholder from a video element in a node filter of its own. The
  # filter of Camaleon runs first, also for a name that the schema does not hold.
  it 'keeps the first of two style attributes of a video element that the schema admits by a pattern' do
    start_editor_again("settings.valid_elements = '*[*]';")

    content = round_trip('<video style="width: 10px;" style="width: 99px;" src="/a.mp4" controls="controls"></video>')

    expect(content).to include('<video', 'width: 10px')
    expect(content).not_to include('99px')
  end

  # TinyMCE makes a span from a strike or a font element in a node filter of its own, and writes
  # the style of that span. The filter of Camaleon runs before that filter.
  it 'keeps the strike-through and the color of an element with two style attributes' do
    expect(round_trip('<p><strike style="color: red;" style="color: blue;">t</strike></p>'))
      .to eq('<p><span style="color: red; text-decoration: line-through;">t</span></p>')
    expect(round_trip('<p><font color="red" style="font-weight: bold;" style="font-style: italic;">t</font></p>'))
      .to eq('<p><span style="font-weight: bold; color: red;">t</span></p>')
  end

  # A rule of the schema can give an element another name in the content. TinyMCE finds a node
  # filter by that name. Code can add such a rule after the editor read the tag name in a content.
  it 'keeps the first of two style attributes of an element that a schema rule gives another name' do
    round_trip('<p><x-el>t</x-el></p>')
    page.execute_script("tinymce.get('post_content').schema.addValidElements('y-el/x-el[*]');")

    expect(round_trip('<p><x-el style="color: red;" style="position: fixed;">t</x-el></p>'))
      .to eq('<p><y-el style="color: red;">t</y-el></p>')
  end

  # The editor read the lists of all node filters one time for each new tag name. A content with
  # many tag names then took very long. The save scan admits such names in a DOCTYPE in capitals.
  it 'reads the lists of the node filters one time for a content with many new tag names' do
    content = "<p>t</p><!DOCTYPE #{(1..50).map { |number| "<a-#{number}" }.join(' ')}>"

    reads = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content'), read = editor.parser.getNodeFilters, reads = 0;
        editor.parser.getNodeFilters = function () { reads++; return read.apply(this, arguments); };
        editor.setContent(#{content.to_json});
        return reads;
      })()
    JS

    expect(reads).to eq(1)
  end

  # The parser of an old TinyMCE 4, such as 4.7.4, has no getNodeFilters function. The setup of the
  # page removes that function before the setup of Camaleon reads it.
  it 'starts the editor, and keeps the first style attribute, when the parser cannot give its node filters' do
    start_editor_again(<<~JS)
      var setup = settings.setup;
      settings.setup = function (editor) {
        editor.on('PreInit', function () { editor.parser.getNodeFilters = undefined; });
        setup(editor);
      };
    JS

    expect(round_trip('<p style="color: red;" style="position: fixed;">t</p>')).to eq('<p style="color: red;">t</p>')
  end

  # TinyMCE raises an error when the name "constructor" gets a filter. The text "<constructor" in
  # an attribute value is no tag, so the name gets no filter and the content loads.
  it 'loads content with the text of a tag name that TinyMCE gives no filter' do
    expect(round_trip('<p title="a <constructor b">t</p>')).to include('constructor b">t</p>')
  end

  # By default, TinyMCE removes an href or src value with the text "javascript:" at any place, and
  # a data: URL that is no image. It removes the value before the filter of Camaleon gets the
  # attributes, so the later attribute took the place of the first one. The save scan admits each
  # of these first values.
  it 'keeps the first href and the first src when TinyMCE removes such a value by default' do
    expect(round_trip('<p><a href="/safe?u=javascript%3Avoid(0)" href="/other">l</a></p>'))
      .to eq('<p><a href="/safe?u=javascript%3Avoid(0)">l</a></p>')
    expect(round_trip('<p><a href="data:text/plain,hi" href="/other">l</a></p>'))
      .to eq('<p><a href="data:text/plain,hi">l</a></p>')
    expect(round_trip('<p><img src="/favicon.ico?javascript:" src="/favicon.ico" alt="a" /></p>'))
      .to eq('<p><img src="/favicon.ico?javascript:" alt="a" /></p>')
  end

  it 'keeps such a first href in a paragraph that a command inserts in a paragraph' do
    expect(insert_in_paragraph('<p><a href="/safe?u=javascript%3Avoid(0)" href="/other">l</a></p>'))
      .to eq(%(<p>a</p>\n<p><a href="/safe?u=javascript%3Avoid(0)">l</a></p>\n<p>bc</p>))
  end

  # The editor removes no URL value. The save scan refuses a script URL of a role that it does not
  # trust, and a trusted role can store one.
  it 'returns a link with a script URL as written' do
    content = '<p><a href="javascript:void(0)">l</a></p>'

    expect(round_trip(content)).to eq(content)
  end

  # TinyMCE reads all ASCII letters and digits after "&#" as one numeric character reference, and
  # takes the number at their start. The HTML parser reads "&#106q;" as "jq;". The save scan
  # refuses such a reference in an attribute value of a role that it does not trust.
  it 'reads "&#106q;" in a URL value as the character "j" alone (a limit of TinyMCE)' do
    expect(round_trip('<p><a href="&#106q;avascript:void(0)">l</a></p>'))
      .to eq('<p><a href="javascript:void(0)">l</a></p>')
  end

  # TinyMCE makes two characters from a number above U+10FFFF, and the author of the reference
  # chooses the first one. The HTML parser reads U+FFFD. The second character is a lone surrogate,
  # so the example reads only the start of the content.
  it 'reads a reference to a number above U+10FFFF as another character (a limit of TinyMCE)' do
    start = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p title="a&#10659840;b">t</p>');
        return editor.getContent().slice(0, 12);
      })()
    JS

    expect(start).to eq('<p title="aj')
  end

  # TinyMCE removes each U+FEFF from the markup at a save. The save scan refuses U+FEFF in an
  # attribute value of a role that it does not trust.
  it 'removes U+FEFF from an attribute value (a limit of TinyMCE)' do
    expect(round_trip('<p title="a&#65279;b">t</p>')).to eq('<p title="ab">t</p>')
    expect(round_trip('<p><a href="java&#65279;script:void(0)">l</a></p>'))
      .to eq('<p><a href="javascript:void(0)">l</a></p>')
  end

  # The HTML standard has names that need no ";", such as "lt". The HTML parser keeps "&ltp;" in
  # an attribute value as written. TinyMCE reads it as the text of an element. The save scan
  # refuses such a reference in an attribute value of a role that it does not trust.
  it 'reads "&ltp;" in an attribute value as "<p;" (a limit of TinyMCE)' do
    expect(round_trip('<p title="&ltp; a">t</p>')).to eq('<p title="&lt;p; a">t</p>')
  end

  # The settings of the page win. TinyMCE then removes a value that it reads as a script URL, and
  # a later attribute takes its place.
  it 'removes such a value when the page gives allow_script_urls: false (intended)' do
    start_editor_again('settings.allow_script_urls = false;')

    expect(round_trip('<p><a href="javascript:void(0)">l</a></p>')).to eq('<p><a>l</a></p>')
    expect(round_trip('<p><a href="/safe?u=javascript%3Avoid(0)" href="/other">l</a></p>'))
      .to eq('<p><a href="/other">l</a></p>')
  end

  # An editor of a page that gives its own setup has no filter of Camaleon. The URL filter of
  # TinyMCE is its guard against a later script URL, which the save scan does not read.
  it 'keeps the URL filter of TinyMCE in an editor of a page that gives its own setup' do
    start_editor_again('settings.setup = function () {};')

    expect(round_trip('<p><a href="/safe" href="javascript:void(0)">l</a></p>')).to eq('<p><a href="/safe">l</a></p>')
  end

  it 'returns an element with no such attributes as written' do
    content = '<p style="color: red;" title="a"><a href="/safe" title="b">l</a></p>'

    expect(round_trip(content)).to eq(content)
  end
end
