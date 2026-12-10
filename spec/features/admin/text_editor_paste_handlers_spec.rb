# frozen_string_literal: true

# A paste brings markup from another page. A page can put any markup on the clipboard in its copy
# handler, and a browser copies the on* attributes of a selection. The text editors of Camaleon give
# all attributes to some elements (div, p, span, a and others). A pasted on* attribute thus stayed
# in the content. Its handler ran in the document of the editor, which has the origin of the admin
# page, when the mouse moved over the pasted text. An admin save also stored it, and the page showed
# it. The editor runs in the browser, so a request spec cannot show this. This spec pastes into the
# editor of a post.
RSpec.describe 'Event handlers in markup pasted into a text editor', :js do
  let(:post_type_id) { CamaleonCms::Site.first.post_types.where(slug: :post).pick(:id) }
  let(:handlers) do
    '<div onmouseover="window.top.camaPasteRan = 1">div</div>' \
      '<p onclick="window.top.camaPasteRan = 2"><span onmouseover="window.top.camaPasteRan = 3">span</span>' \
      '<a href="/x" onclick="window.top.camaPasteRan = 4">link</a></p>'
  end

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

  # Pastes the markup at the end of the content with a paste event, as a browser sends it.
  def paste(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>written</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        var clipboard = new DataTransfer();
        clipboard.setData('text/html', markup);
        editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
        return editor.getContent();
      })(arguments[0])
    JS
  end

  # Pastes the markup at the end of the content with the paste command, as a plugin does.
  def paste_command(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent('<p>written</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: markup });
        return editor.getContent();
      })(arguments[0])
    JS
  end

  # Sends mouseover and click events to each element of the document of the editor.
  def hover_and_click_everything
    page.execute_script(<<~JS)
      var elements = tinymce.get('post_content').getBody().querySelectorAll('*');
      for (var i = 0; i < elements.length; i++) {
        elements[i].dispatchEvent(new MouseEvent('mouseover', { bubbles: true }));
        elements[i].dispatchEvent(new MouseEvent('click', { bubbles: true }));
      }
    JS
    sleep 0.5
  end

  # The names of the on* attributes in the markup, as a browser parses it.
  def on_attributes_as_a_browser_reads(markup)
    page.evaluate_script(<<~JS, markup)
      (function (markup) {
        var elements = new DOMParser().parseFromString(markup, 'text/html').querySelectorAll('*'), names = [];
        for (var i = 0; i < elements.length; i++) {
          for (var j = 0; j < elements[i].attributes.length; j++) {
            if (/^on/i.test(elements[i].attributes[j].name)) names.push(elements[i].attributes[j].name);
          }
        }
        return names;
      })(arguments[0])
    JS
  end

  def handler_ran
    page.evaluate_script('window.camaPasteRan')
  end

  # A tag that makes the editor leave a paste as it was before the paste plugin reads it. TinyMCE
  # drops the href of a tag whose attributes hold the text data-mce-type. Without the second title,
  # TinyMCE keeps that href, so the editor does not remove the later attributes of the paste.
  def tag_that_keeps_the_paste
    '<a href="/safe" title="a" title="data-mce-type">kept</a>'
  end

  it 'takes the on* attributes out of pasted markup, and runs no pasted handler' do
    open_editor

    content = paste("<p>pasted</p>#{handlers}")
    hover_and_click_everything

    expect(content).to include('written', 'pasted', 'div', 'span', '<a href="/x">link</a>')
    expect(content).not_to match(/\son[a-z]/i)
    expect(handler_ran).to be_nil
  end

  # The media plugin reads the content of a video, an audio and an object element as text, but a
  # browser reads it as markup. A comment, a CDATA section and a processing instruction can hide
  # markup from the editor. The editor reads such a node to its end, and a browser can end it at the
  # first ">". An attribute whose name starts with data-mce- is written back under another name: the
  # media plugin writes data-mce-p-onerror as onerror.
  it 'takes the on* attributes out of media content, and out of markup that the editor reads as text' do
    open_editor
    handler = 'onerror="window.top.camaPasteRan = 5"'
    markups = [
      %(<p>pasted</p><object data="x.swf"><img src="x.png" alt="" #{handler}></object>),
      %(<p>pasted</p><video controls><source src="x.mp4" #{handler}></video>),
      %(<p>pasted</p><audio controls><source src="x.mp3" #{handler}></audio>),
      %(<p>pasted</p><!---><div onmouseover="window.top.camaPasteRan = 6">x</div>-->),
      %(<p>pasted</p><![CDATA[ ><div onmouseover="window.top.camaPasteRan = 7">x</div> ]]>),
      %(<p>pasted</p><?x ><div onmouseover="window.top.camaPasteRan = 8">x</div>?>),
      %(<p>pasted</p><img src="x.png" alt="" data-mce-object="video" data-mce-p-#{handler} data-mce-p-src="x.mp4">)
    ]

    markups.each do |markup|
      content = paste(markup)

      expect(content).to include('written', 'pasted')
      expect(content).not_to match(/\son[a-z]/i), "#{markup} gave #{content}"
    end
    hover_and_click_everything
    expect(handler_ran).to be_nil
  end

  # The editor reads the content of a video, an audio and an object element as raw text. That text
  # ends at the first end tag of the element. That end tag can also be in an attribute value, or in
  # the raw text of an iframe or a style element. The markup after that end tag is then live in the
  # editor, but a browser reads it inside the element.
  it 'takes the on* attributes out of markup after a media end tag in an attribute or in raw text' do
    open_editor
    markups = [
      %(<p>pasted</p><video controls><a title="</video><div onmouseover='window.top.camaPasteRan = 20'>x</div>">) +
        'y</a></video>',
      %(<p>pasted</p><object data="x.swf"><iframe></object><div onmouseover="window.top.camaPasteRan = 21">) +
        'x</div></iframe></object>',
      %(<p>pasted</p><audio controls><style></audio><div onmouseover="window.top.camaPasteRan = 22">) +
        'x</div></style></audio>'
    ]

    markups.each do |markup|
      content = paste(markup)
      hover_and_click_everything

      expect(content).to include('written', 'pasted')
      expect(on_attributes_as_a_browser_reads(content)).to be_empty, "#{markup} gave #{content}"
      expect(handler_ran).to be_nil
    end
  end

  # The editor reads the text of a style, a title or another raw text element as text. A browser
  # reads that text as markup inside an svg or a math element. The editor validates nothing in the
  # content of a video, an audio or an object element, so that markup stayed there. A video inside
  # an element with a data-ephox-embed-iri attribute gets no placeholder: its content is live.
  it 'takes the markup out of raw text that a browser reads as markup in an svg or a math element' do
    open_editor
    markups = [
      %(<p>pasted</p><div data-ephox-embed-iri="x"><video controls><svg><style>) +
        %(<div onmouseover="window.top.camaPasteRan = 23">x</div></style></svg></video></div>),
      %(<p>pasted</p><object data="x.swf"><svg><title><div onmouseover="window.top.camaPasteRan = 24">) +
        'x</div></title></svg></object>',
      %(<p>pasted</p><audio controls><math><textarea><div onmouseover="window.top.camaPasteRan = 25">) +
        'x</div></textarea></math></audio>',
      '<p>pasted</p><video controls><svg><noscript><script>window.top.camaPasteRan = 26;</script>' \
      '</noscript></svg></video>'
    ]

    markups.each do |markup|
      content = paste(markup)
      hover_and_click_everything

      expect(content).to include('written', 'pasted')
      expect(content).not_to include('<script'), "#{markup} gave #{content}"
      expect(on_attributes_as_a_browser_reads(content)).to be_empty, "#{markup} gave #{content}"
      expect(handler_ran).to be_nil
    end
  end

  # A browser uses the first of two attributes with the same name. The filter removes each copy that
  # it removes alone: each on* copy, and the href copy with a script URL.
  it 'takes each copy of a repeated on* attribute out of pasted markup' do
    open_editor

    content = paste('<p>pasted</p><div onmouseover="window.top.camaPasteRan = 18" onmouseover="x">div</div>' \
                    '<object data="x.swf"><a href="javascript:window.top.camaPasteRan = 19" href="/x">x</a></object>')
    hover_and_click_everything

    expect(content).to include('written', 'pasted', 'div')
    expect(content).not_to match(/\son[a-z]|script:/i)
    expect(handler_ran).to be_nil
  end

  # The editor removes a script URL from an attribute. It does not remove one from media content,
  # which it reads as text, or from the action attribute of a form. It keeps a srcdoc attribute in
  # media content.
  # A srcdoc document has the origin of the page. The browser removes white space and control
  # characters from a URL, and the editor decodes %-escapes. The filter reads a URL the same way.
  it 'takes script URLs and srcdoc attributes out of pasted markup' do
    open_editor
    markups = [
      '<p>pasted</p><video controls><a href="javascript:window.top.camaPasteRan = 13">x</a></video>',
      '<p>pasted</p><video controls><source src="javascript:window.top.camaPasteRan = 14"></video>',
      '<p>pasted</p><audio controls><a href="java&#9;script:window.top.camaPasteRan = 15">x</a></audio>',
      '<p>pasted</p><object data="x.swf"><a href="%6Aavascript:window.top.camaPasteRan = 16">x</a></object>',
      '<p>pasted</p><object data="x.swf"><iframe srcdoc="&lt;b&gt;x&lt;/b&gt;"></iframe></object>',
      '<p>pasted</p><form action="javascript:window.top.camaPasteRan = 17"><button>go</button></form>',
      '<p>pasted</p><object data="x.swf"><a href="vbscript:x" data="mhtml:x">x</a></object>',
      '<p>pasted</p><object data="x.swf"><button formaction="javascript:x">go</button>' \
      '<video poster="javascript:x"></video><table background="javascript:x"></table>' \
      '<svg><a xlink:href="javascript:x"><text>x</text></a></svg></object>',
      # The editor writes a data-mce-href attribute back as href, with no check of its URL.
      '<p>pasted <a href="/x" data-mce-href="javascript:window.top.camaPasteRan = 27">x</a></p>',
      # An SVG animation puts its to, from, by or values into the href of the link.
      '<p>pasted</p><object data="x.swf"><svg><a><set attributeName="href" to="javascript:x"/>' \
      '<animate attributeName="href" values="/x;javascript:x" from="javascript:x" by="javascript:x"/>' \
      '<text>x</text></a></svg></object>'
    ]

    markups.each do |markup|
      content = paste(markup)

      expect(content).to include('written', 'pasted')
      expect(content).not_to match(/script:|mhtml:|srcdoc/i), "#{markup} gave #{content}"
    end
  end

  # A use element copies the elements of its target into the page, with their on* attributes. The
  # target can be in the document of a data: URL, and an SVG animation can put such a URL into the
  # href. The filter removes no other attribute because of its data: URL. The last paste holds one
  # in the poster of a video element, and it stays.
  it 'takes data: URLs out of the SVG use elements of pasted markup' do
    open_editor
    target = "data:image/svg+xml,&lt;svg xmlns='http://www.w3.org/2000/svg'&gt;" \
             "&lt;image id='x' href='1' onerror='top.camaPasteRan = 31'/&gt;&lt;/svg&gt;#x"
    markups = [
      %(<p>pasted</p><video controls><svg><use href="#{target}"></use></svg></video>),
      '<p>pasted</p><object data="x.swf"><svg><use xlink:href=" da&#9;ta:image/svg+xml,x#x"></use></svg></object>',
      %(<p>pasted</p><audio controls><svg><use href="/x.svg#y"><set attributeName="href" to="#{target}"/>) +
        %(<animate attributeName="href" values="/x.svg#y;#{target}"/></use></svg></audio>)
    ]

    markups.each do |markup|
      content = paste(markup)

      expect(content).to include('written', 'pasted', '<use')
      expect(content).not_to match(/data:|onerror/i), "#{markup} gave #{content}"
    end

    content = paste('<p>pasted</p><video controls poster="data:image/png;base64,AAAA"></video>')

    expect(content).to include('poster="data:image/png;base64,AAAA"')
  end

  # The editor removes a base element and a meta element from a paste, but not from media content,
  # which it reads as text. The page that shows the content resolves its relative URLs, also the src
  # of a script, against the base. A meta element with a refresh sends the visitor to another page.
  # A browser uses the first of two http-equiv attributes.
  it 'takes base elements and meta elements with a refresh out of pasted markup' do
    open_editor
    markups = [
      '<p>pasted</p><video controls><base href="https://other.example/"></video>',
      '<p>pasted</p><object data="x.swf"><meta http-equiv="Refresh" content="0;url=https://other.example/"></object>',
      '<p>pasted</p><audio controls><meta http-equiv="refresh" http-equiv="x" content="0;url=/x"></audio>'
    ]

    markups.each do |markup|
      content = paste(markup)

      expect(content).to include('written', 'pasted')
      expect(content).not_to match(/<base|<meta/i), "#{markup} gave #{content}"
    end
  end

  # A meta element with no refresh stays in media content. Outside media content, the paste plugin
  # of TinyMCE removes each meta element.
  it 'keeps a meta element with no refresh in pasted media content' do
    open_editor

    content = paste('<p>pasted</p><video controls><meta itemprop="name" content="x"></video>')

    expect(content).to include('written', 'pasted', '<meta itemprop="name" content="x" />')
  end

  # A drag from another text editor of the page holds the DOM markup of that editor. There a video,
  # audio, object, embed or iframe element is a placeholder of the media plugin, with data-mce-
  # attributes. The filter makes the media element from its placeholder again, and then filters it.
  it 'keeps the media element of a pasted media placeholder, without its on* attributes' do
    open_editor
    markup = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><video controls="controls" src="x.mp4" width="300" height="150">' +
          '<source src="x.mp4" onerror="window.top.camaPasteRan = 28" /></video></p>' +
          '<p><audio controls="controls" src="x.mp3"></audio></p>' +
          '<p><iframe src="about:blank" width="300" height="150"></iframe></p>' +
          '<p><object data="x.swf" width="10" height="20"><param name="movie" value="x.swf" /></object></p>' +
          '<p><embed src="x.swf" width="10" height="20" /></p>');
        return editor.getBody().innerHTML;
      })()
    JS

    content = paste(markup)
    hover_and_click_everything

    expect(markup).to include('data-mce-object="video"', 'data-mce-object="audio"', 'data-mce-object="iframe"',
                              'data-mce-object="object"', 'data-mce-object="embed"')
    expect(content).to include('<video src="x.mp4" controls="controls" width="300" height="150"',
                               '<source src="x.mp4" />', '<audio src="x.mp3" controls="controls"',
                               '<iframe src="about:blank" width="300" height="150"',
                               '<object data="x.swf" width="10" height="20"',
                               '<param name="movie" value="x.swf" />', '<embed src="x.swf" width="10" height="20"')
    expect(content).not_to match(/\son[a-z]|mce-object|mce-shim/i)
    expect(handler_ran).to be_nil
  end

  # The DOM markup of an editor holds helper elements with a data-mce-bogus attribute. Examples are
  # the marks of the "Show invisible characters" command and of the search, and the resize handles.
  # The parser of the editor removes such an element and keeps its content. It removes the element
  # with its content when the value is "all", or when the content is raw text.
  it 'takes the helper elements of an editor out of pasted markup, as the editor does' do
    open_editor

    content = paste('<p>pasted <span data-mce-bogus="1" class="mce-nbsp">kept</span> ' \
                    '<span class="mce-match-marker" data-mce-bogus="1"><b onclick="x">found</b></span></p>' \
                    '<div id="mceResizeHandlenw" data-mce-bogus="all" class="mce-resizehandle">gone</div>' \
                    '<p>next<textarea data-mce-bogus="1">rawtext</textarea></p>')

    expect(content).to include('written', 'pasted', 'kept', '<strong>found</strong>', 'next')
    expect(content).not_to match(/mce-nbsp|mce-match-marker|mce-resizehandle|gone|rawtext|textarea|bogus/)
  end

  # The parser of TinyMCE can skip an element whose first attribute is data-mce-bogus="all", with
  # its content, and the walk of the filter then does not see that content. After an element that
  # has an attribute and that its schema does not know, the parser of the editor does not always
  # skip it. The filter thus writes a paste with the text data-mce-bogus again, without the skipped
  # content.
  it 'takes the markup out of a pasted element that the parser of the filter skips' do
    open_editor
    markups = [
      '<p>pasted</p><foo a="b"></foo><bar data-mce-bogus="all">' \
      '<div onmouseover="window.top.camaPasteRan = 32">x</div></bar>',
      '<p>pasted</p><foo a></foo><div data-mce-bogus="all" data-mce-bogus="">' \
      '<div onmouseover="window.top.camaPasteRan = 33">x</div></div>'
    ]

    markups.each do |markup|
      content = paste(markup)
      hover_and_click_everything

      expect(content).to include('written', 'pasted')
      expect(content).not_to match(/\son[a-z]/i), "#{markup} gave #{content}"
      expect(handler_ran).to be_nil
    end
  end

  # A page can keep scripts in a text editor, as the camaleon_editor plugin does. A placeholder of
  # the media plugin can also name a script element.
  it 'takes the scripts out of pasted markup in an editor that keeps scripts' do
    open_editor
    start_editor_again("settings.extended_valid_elements += ',script[*]';")

    content = paste('<p>pasted</p><script>window.top.camaPasteRan = 9;</script>' \
                    '<video controls><script>window.top.camaPasteRan = 10;</script></video>' \
                    '<img src="x.png" alt="" data-mce-object="script" data-mce-p-src="x.js">')

    expect(content).to include('written', 'pasted')
    expect(content).not_to include('script')
    expect(handler_ran).to be_nil
  end

  # The filter of a page (paste_preprocess) runs before the filter of Camaleon.
  it 'takes the on* attributes out of the markup that the filter of the page gives' do
    open_editor
    start_editor_again(<<~JS)
      settings.paste_preprocess = function (plugin, args) { args.content += '<div onclick="window.top.camaPasteRan = 11">page</div>'; };
    JS

    content = paste('<p>pasted</p>')

    expect(content).to include('pasted', 'page')
    expect(content).not_to match(/\son[a-z]/i)
  end

  # The paste plugin parses a paste with a parser of its own, and wrote the last of two attributes
  # with one name. A browser uses the first one.
  it 'keeps the first of two attributes with one name in pasted markup' do
    open_editor

    expect(paste('<a href="/safe" href="/other">link</a>')).to include('<a href="/safe">link</a>')
    expect(paste('<p title="first" title="second">text</p>')).to include('<p title="first">text</p>')
    expect(paste('<div class="first" class="second">text</div>')).to include('<div class="first">text</div>')
  end

  # The paste plugin gives a paste with a mark of Word, such as the class MsoNormal, to its Word
  # filter first. That filter wrote the last of two attributes with one name.
  it 'keeps the first of two attributes with one name in a paste with a mark of Word' do
    open_editor
    markup = '<a href="/safe" href="/other" class="MsoNormal">link</a>'

    expect(paste(markup)).to include('<a href="/safe">link</a>')
    expect(paste_command(markup)).to include('<a href="/safe">link</a>')
  end

  # The paste plugin removes a list mark of Word and a final br element with expressions on the
  # text of the paste. So the editor changes only the tag that has the two attributes.
  it 'leaves the other markup of a paste with two attributes with one name as it was' do
    open_editor
    list = '<p %<title>s class=MsoListParagraph style="mso-list:l0 level1 lfo1"><![if !supportLists]>' \
           '<span style="mso-list:Ignore">1.<span>&nbsp;&nbsp;</span></span><![endif]>Item one</p>'

    content = paste(format(list, title: 'title="1" title="2"'))

    expect(content).to eq(paste(format(list, title: 'title="1"')))
    expect(content).not_to include('supportLists')
    expect(paste('<p title="1" title="2">Para</p><br>')).to eq(paste('<p title="1">Para</p><br>'))
  end

  # The parser of TinyMCE reads the content of a style element as text. The editor reads it in the
  # same way before the paste plugin gets the paste.
  it 'keeps the first of two attributes in a paste that also has a tag in the text of a style element' do
    open_editor
    markup = '<a href="/safe" href="/other" class="MsoNormal">link</a><style><b x=1 x=2></style>'

    expect(paste(markup)).to include('<a href="/safe">link</a>')
  end

  # TinyMCE drops the href of an element whose attributes hold the text data-mce-type. Without the
  # second title attribute, TinyMCE keeps that href. So the editor does not change this paste.
  it 'leaves a paste as it was when the parser of TinyMCE reads the changed markup in another way' do
    open_editor

    content = paste('<a href="/safe" title="a" title="data-mce-type" class="MsoNormal">link</a>')

    expect(content).to include('link')
    expect(content).not_to include('<a')
  end

  # An expression of the editor took very long for a tag that the paste leaves open.
  it 'pastes markup with a tag that the markup leaves open' do
    open_editor

    expect(paste("<p>pasted</p><a#{' x' * 22}")).to include('pasted')
  end

  # The parser of TinyMCE raises an error for a tag with the name "constructor". The paste plugin
  # then gets the paste as it was.
  it 'gives the paste plugin a paste as it was when the parser of TinyMCE raises an error' do
    open_editor
    start_editor_again(<<~JS)
      settings.paste_preprocess = function (plugin, args) { window.camaPasteBefore = args.content; };
    JS
    markup = '<p title="1" title="2">pasted</p><constructor>x</constructor>'

    paste(markup)

    expect(page.evaluate_script('window.camaPasteBefore')).to eq(markup)
  end

  # One white space character can be between a value in quotes and the end of the tag. The parser
  # of TinyMCE then ends the tag at a ">" in that value. A value with no quotes ends at white
  # space. So the editor puts two spaces in the place of a later attribute.
  it 'keeps a tag as one tag for the parser of TinyMCE when it removes a later attribute' do
    open_editor
    pastes = ['<a class="MsoNormal" href="/a>b" href="/other">link</a>',
              '<a class="MsoNormal" href="/a>b" href="/other" >link</a>',
              '<a class="MsoNormal" href=/safe href="/other"title=t>link</a>']

    pastes.each do |markup|
      content = paste(markup)

      expect(content).to include('link')
      expect(content).not_to include('/other')
    end
  end

  # The parser of TinyMCE reads width=2/ before the end of a tag as a value, and as the mark of an
  # empty element. So the editor keeps that mark when it removes the later attribute.
  it 'keeps the mark of an empty element when it removes a later attribute that holds the mark' do
    open_editor

    content = paste('<table class=MsoNormal><tr><td width=1 width=2/>x</tr></table>')

    expect(content).to include('<td width="1">')
    expect(content).not_to include('width="2')
  end

  # A "/" in a later attribute can be the first "/" of the tag. Without that attribute, the "/" at
  # the end of the tag is the first one, and the parser of TinyMCE reads an empty element. So the
  # editor puts a space after that "/".
  it 'keeps a tag open when it removes a later attribute with the first "/" of the tag' do
    open_editor
    cell = '<table class=MsoNormal><tr><td width=1 width=9/9 colspan=%<colspan>s>x</td></tr></table>'

    ['2/', '2 /', '"2"/'].each do |colspan|
      content = paste(format(cell, colspan: colspan))

      expect(content).to include('width="1">x</td>')
      expect(content).not_to include('9/9')
    end
  end

  # An attribute with no value can stand before a later attribute that an "=" follows. With only
  # white space in the place of the later one, the parser of TinyMCE gives the "=" and its value to
  # the attribute before. So the editor puts a comma in that place.
  it 'keeps an attribute with no value as it was when it removes a later attribute before an "="' do
    open_editor

    link = paste('<a class=MsoNormal href="/safe" name href="/other"="x">link</a>')
    cell = paste('<table class=MsoNormal><tr><td width=1 rowspan width="9" ="3">x</td></tr></table>')

    expect(link).to include('href="/safe"')
    expect(link).not_to include('/other')
    expect(cell).to include('width="1">x</td>')
    expect(cell).not_to include('width="9"')
  end

  # The parser of TinyMCE pairs the quotes of a tag to find its end. Without the quotes of a later
  # attribute, the next quotes can pair in another way, and the tag then ends at another place. So
  # the editor tries again and leaves the quotes of the later attribute in its place.
  it 'leaves the quotes of a later attribute when the tag ends at another place without them' do
    open_editor

    link = paste('<a class=MsoNormal href="/safe" name href="/other"="a>b">link</a>')
    cell = paste('<table class=MsoNormal><tr><td width=1 width="9""a>b">x</td></tr></table>')

    expect(link).to include('href="/safe"')
    expect(link).not_to include('/other')
    expect(cell).to include('<td width="1">')
    expect(cell).not_to include('width="9"')
  end

  # The parser of TinyMCE finds the end of a tag from its white space, its quotes and its ">"
  # characters. With only the quotes of a later attribute left, a tag can still end at another
  # place. So the editor tries a third time, and puts a comma in the place of each other character
  # of that attribute.
  it 'keeps the place of the tag end when the quotes of a later attribute alone do not keep it' do
    open_editor

    link = paste(%(<a class=MsoNormal href="/safe" href=x'y'z title="a>b">link</a>))
    after_quote = paste(%(<p class=MsoNormal title='t>y</p><a href="/safe" 'href="/other">link</a>))

    expect(link).to include('href="/safe"')
    expect(link).not_to include("x'y'z")
    expect(after_quote).to include('<a href="/safe">link</a>')
    expect(after_quote).not_to include('/other')
  end

  # The Word filter of the paste plugin removes the text of an img tag after the editor read the
  # paste. The a tag then has two href attributes, and that filter writes the last one.
  it 'keeps the last attribute of a tag that the paste plugin makes after the editor read the paste (intended)' do
    open_editor

    content = paste('<a href="/safe" <img> href="/other" class="MsoNormal">link</a>')

    expect(content).to include('<a href="/other">link</a>')
  end

  # The Word filter of the paste plugin skips the content of an element with data-mce-bogus="all".
  # The editor reads that content. For the editor, the processing instruction there ends in the br
  # tag, so the a tag is a part of that instruction.
  it 'keeps the last attribute of a tag after an element with data-mce-bogus all (intended)' do
    open_editor

    content = paste('<p class="MsoNormal">k</p><div data-mce-bogus="all"><?x ]]></div>' \
                    '<a href="/safe" href="/other">link</a><br/>')

    expect(content).to include('<a href="/other">link</a>')
  end

  # A browser uses the first of two href attributes, which is a script URL here. So the filter
  # removes the script URL, and the later address does not take its place.
  it 'removes each later attribute when the first one is a script URL' do
    open_editor

    content = paste('<a href="javascript:alert(1)" href="/other">link</a>')

    expect(content).to include('<a>link</a>')
    expect(content).not_to include('/other', 'javascript')
  end

  # The paste plugin parses a paste with a parser of its own, which has the URL filter of TinyMCE.
  # The setup of Camaleon turns that filter off only for the parser and the serializer of the editor.
  it 'removes a data: URL that is no image from pasted markup' do
    open_editor
    markup = '<p><a href="data:text/html,x">link</a></p>'

    expect(paste(markup)).to include('<a>link</a>')
    expect(paste_command(markup)).to include('<a>link</a>')
  end

  # A placeholder of the media plugin holds the attributes of its media element in data-mce-p-
  # attributes. The filter makes the media element from the first copy of each attribute.
  it 'keeps the first of two attributes with one name of a pasted media placeholder' do
    open_editor
    placeholder = '<img class="mce-object mce-object-video" data-mce-object="video" width="320" width="111" ' \
                  'height="240" data-mce-p-src="/a.mp4" data-mce-p-src="/b.mp4">'

    content = paste("<p>pasted</p>#{placeholder}")

    expect(content).to include('src="/a.mp4"', 'width="320"')
    expect(content).not_to include('/b.mp4', 'width="111"')
  end

  # The editor leaves each of these pastes as it was before the paste plugin reads it. So the
  # filter gets each copy of an attribute. The first data-mce-object says if the element is a
  # placeholder, and of what.
  it 'makes the media element of a pasted placeholder from its first data-mce-object attribute' do
    open_editor
    placeholder = '<p>pasted</p><img class="mce-object mce-object-video" data-mce-object="%<first>s" ' \
                  'data-mce-p-src="/a.mp4" data-mce-object="%<last>s" width="320" height="240">'

    audio_last = paste(format(placeholder, first: 'video', last: 'audio') + tag_that_keeps_the_paste)
    other_last = paste(format(placeholder, first: 'video', last: 'other') + tag_that_keeps_the_paste)
    other_first = paste(format(placeholder, first: 'other', last: 'video') + tag_that_keeps_the_paste)

    expect(audio_last).to include('<video', 'src="/a.mp4"')
    expect(audio_last).not_to include('<audio')
    expect(other_last).to include('<video', 'src="/a.mp4"')
    expect(other_first).not_to include('<video', '/a.mp4')
  end

  # The editor leaves each of these pastes as it was before the paste plugin reads it. So the
  # filter itself removes the later attributes: before it removes a script URL, and from the
  # preview of an iframe, which has the size.
  it 'removes the later attributes in the filter when the paste still has them' do
    open_editor
    preview = '<p>pasted</p><span class="mce-preview-object mce-object-iframe" data-mce-object="iframe" ' \
              'data-mce-p-src="about:blank"><iframe src="about:blank" width="100" width="999" height="50" ' \
              'height="777"></iframe><span class="mce-shim"></span></span>'

    link = paste("<a href=\"javascript:alert(1)\" href=\"/other\">link</a>#{tag_that_keeps_the_paste}")
    iframe = paste(preview + tag_that_keeps_the_paste)

    expect(link).to include('<a>link</a>')
    expect(link).not_to include('/other', 'javascript')
    expect(iframe).to include('<iframe', 'width="100"', 'height="50"')
    expect(iframe).not_to include('999', '777')
  end

  # The filter writes a paste again when it removes something, or when the paste has a video, an
  # audio or an object element. It also writes a paste with the text data-mce-bogus again. It does
  # not change another paste. The filter of the page runs before the filter of Camaleon. A listener
  # that the page adds at the start of the editor runs after it.
  it 'does not change a paste with nothing to remove' do
    open_editor
    start_editor_again(<<~JS)
      settings.paste_preprocess = function (plugin, args) { window.camaPasteBefore = args.content; };
      settings.init_instance_callback = function (editor) {
        editor.on('PastePreProcess', function (e) { window.camaPasteAfter = e.content; });
      };
    JS
    markup = '<p class=a>pasted <b>x</b><br></p>'

    paste(markup)

    expect(page.evaluate_script('window.camaPasteBefore')).to include('class=a')
    expect(page.evaluate_script('window.camaPasteAfter')).to eq(page.evaluate_script('window.camaPasteBefore'))

    paste("#{markup}<video controls></video>")

    expect(page.evaluate_script('window.camaPasteAfter')).to include('class="a"', '<br />')

    paste("#{markup}<p>data-mce-bogus</p>")

    expect(page.evaluate_script('window.camaPasteAfter')).to include('class="a"', '<br />', 'data-mce-bogus')
  end

  # The filter writes a paste with a video element again only in an editor with the media plugin,
  # which makes the content of that element raw text.
  it 'does not change a paste with a video element in an editor without the media plugin' do
    open_editor
    start_editor_again(<<~JS)
      settings.plugins = settings.plugins.replace(' media', '');
      settings.paste_preprocess = function (plugin, args) { window.camaPasteBefore = args.content; };
      settings.init_instance_callback = function (editor) {
        editor.on('PastePreProcess', function (e) { window.camaPasteAfter = e.content; });
      };
    JS

    paste('<p class=a>pasted <b>x</b><br></p><video controls></video>')

    expect(page.evaluate_script("'media' in tinymce.get('post_content').plugins")).to be(false)
    expect(page.evaluate_script('window.camaPasteBefore')).to include('class=a', '<video')
    expect(page.evaluate_script('window.camaPasteAfter')).to eq(page.evaluate_script('window.camaPasteBefore'))
  end

  # The paste filter reads only pasted markup (the remedy rule of docs/security/permissions.md).
  # The editor keeps the on* attributes that the author writes on the elements that get all
  # attributes.
  it 'keeps the on* attributes of content that is not pasted' do
    open_editor

    content = page.evaluate_script(<<~JS, handlers)
      (function (markup) {
        var editor = tinymce.get('post_content');
        editor.setContent(markup);
        return editor.getContent();
      })(arguments[0])
    JS

    expect(content).to include('onmouseover="window.top.camaPasteRan = 1"', 'onclick="window.top.camaPasteRan = 4"')
  end

  # This example makes a real copy from a page and a real paste, through the clipboard of the
  # browser. Then it moves the mouse over the pasted text. The page has no copy handler: the browser
  # writes the selection with its on* attributes.
  it 'runs no handler of a selection copied from a page and pasted through the clipboard' do
    open_editor
    page.execute_script(<<~JS)
      var source = document.createElement('div');
      source.id = 'copied_source';
      source.innerHTML = '<p>copied <span onmouseover="window.top.camaPasteRan = 12">text</span></p>';
      document.body.insertBefore(source, document.body.firstChild);
      if (document.activeElement) document.activeElement.blur();
      var range = document.createRange();
      range.selectNodeContents(source);
      window.getSelection().removeAllRanges();
      window.getSelection().addRange(range);
    JS
    key_command('c', 'KeyC', 'copy')
    page.execute_script(<<~JS)
      document.getElementById('copied_source').remove();
      var editor = tinymce.get('post_content');
      editor.setContent('<p>written</p>');
      editor.focus();
      editor.selection.select(editor.getBody(), true);
      editor.selection.collapse(false);
    JS
    key_command('v', 'KeyV', 'paste')
    wait_until { page.evaluate_script("tinymce.get('post_content').getContent()").include?('copied') }
    move_mouse_over_editor_text('text')

    expect(page.evaluate_script("tinymce.get('post_content').getContent()")).not_to include('onmouseover')
    expect(handler_ran).to be_nil
  end

  def key_command(key, code, command)
    browser = page.driver.browser
    browser.execute_cdp('Input.dispatchKeyEvent', type: 'keyDown', key: key, code: code, modifiers: 4,
                                                  windowsVirtualKeyCode: key.upcase.ord, commands: [command])
    browser.execute_cdp('Input.dispatchKeyEvent', type: 'keyUp', key: key, code: code, modifiers: 4,
                                                  windowsVirtualKeyCode: key.upcase.ord)
  end

  def move_mouse_over_editor_text(text)
    page.execute_script("tinymce.get('post_content').getContentAreaContainer().scrollIntoView()")
    x, y = page.evaluate_script(<<~JS, text)
      (function (text) {
        var editor = tinymce.get('post_content'), doc = editor.getDoc();
        var walker = doc.createTreeWalker(doc.body, NodeFilter.SHOW_TEXT), node;
        while ((node = walker.nextNode()) && node.nodeValue.indexOf(text) === -1) {}
        var range = doc.createRange();
        range.selectNodeContents(node);
        var frame = editor.getContentAreaContainer().querySelector('iframe').getBoundingClientRect();
        var rect = range.getBoundingClientRect();
        return [frame.left + rect.left + rect.width / 2, frame.top + rect.top + rect.height / 2];
      })(arguments[0])
    JS
    browser = page.driver.browser
    browser.execute_cdp('Input.dispatchMouseEvent', type: 'mouseMoved', x: 0, y: 0)
    browser.execute_cdp('Input.dispatchMouseEvent', type: 'mouseMoved', x: x, y: y)
    sleep 0.5
  end
end
