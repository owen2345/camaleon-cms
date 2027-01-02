# frozen_string_literal: true

# A paste brings markup from another page. A page can put any markup on the clipboard in its copy
# handler, and a browser copies the on* attributes of a selection. The text editors of Camaleon give
# all attributes to some elements (div, p, span, a and others). A pasted on* attribute thus stayed
# in the content. Its handler ran in the document of the editor, which has the origin of the admin
# page, when the mouse moved over the pasted text. An admin save also stored it, and the page showed
# it.
#
# The editor runs in the browser, so a request spec cannot show this. This spec pastes into the
# editor of a post.
#
# Before the filter removes an item that can run code or hide markup, the editor asks the author in
# a dialog box. The paste helper of this spec takes the default choice of that dialog box, which pastes
# without the items. A trusted role can also keep the paste as it came.
RSpec.describe 'Event handlers in markup pasted into a text editor', :js do
  include_context 'with the content editor of a post'

  let(:handlers) do
    '<div onmouseover="window.top.camaPasteRan = 1">div</div>' \
      '<p onclick="window.top.camaPasteRan = 2"><span onmouseover="window.top.camaPasteRan = 3">span</span>' \
      '<a href="/x" onclick="window.top.camaPasteRan = 4">link</a></p>'
  end

  # Creates the content editor again with the settings that a page gives.
  def start_editor_again(settings_js)
    page.execute_script(<<~JS)
      tinymce.get('post_content').remove();
      var settings = cama_get_tinymce_settings({ selector: '#post_content' });
      #{settings_js}
      tinymce.init(settings);
    JS
    wait_for_editor
  end

  # Pastes the markup at the end of the content with a paste event, as a browser sends it. When the
  # dialog box opens, the helper takes the given choice: :remove (the default button), :keep or :cancel.
  # With a selector, the caret is after the first character of the element that it finds in the content.
  # With a key, the paste key comes before the event, and TinyMCE then moves the caret into its paste bin.
  def paste(markup, choice: :remove, editor: 'post_content', **place)
    start_paste(markup, editor: editor, **place)
    choose(choice) if dialog_open?
    editor_content(editor)
  end

  # Sends the paste event and makes no choice.
  def start_paste(markup, editor: 'post_content', content: '<p>written</p>', selector: nil, key: false)
    page.execute_script(<<~JS, markup, editor, content, selector, key)
      (function (markup, id, content, selector, key) {
        var editor = tinymce.get(id), mac = tinymce.Env.mac;
        editor.setContent(content);
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        if (selector) editor.selection.setCursorLocation(editor.getBody().querySelector(selector).firstChild, 1);
        var pasteKey = { key: 'v', keyCode: 86, which: 86, metaKey: mac, ctrlKey: !mac, bubbles: true, cancelable: true };
        if (key) editor.getBody().dispatchEvent(new KeyboardEvent('keydown', pasteKey));
        var clipboard = new DataTransfer();
        clipboard.setData('text/html', markup);
        editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      })(arguments[0], arguments[1], arguments[2], arguments[3], arguments[4])
    JS
  end

  # Pastes the markup with the paste command, as a plugin does. The caret is at the same place as for the
  # paste helper.
  def paste_command(markup, content: '<p>written</p>', selector: nil)
    page.evaluate_script(<<~JS, markup, content, selector)
      (function (markup, content, selector) {
        var editor = tinymce.get('post_content');
        editor.setContent(content);
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        if (selector) editor.selection.setCursorLocation(editor.getBody().querySelector(selector).firstChild, 1);
        editor.execCommand('mceInsertClipboardContent', false, { content: markup });
        return editor.getContent();
      })(arguments[0], arguments[1], arguments[2])
    JS
  end

  def editor_content(editor = 'post_content')
    page.evaluate_script('tinymce.get(arguments[0]).getContent()', editor)
  end

  def dialog_open?
    page.evaluate_script("!!document.querySelector('.mce-window .cama-paste-dialog')")
  end

  # The text of each item that the dialog box shows.
  def dialog_items
    page.evaluate_script(<<~JS)
      [].map.call(document.querySelectorAll('.mce-window .cama-paste-item'), function (item) { return item.textContent; })
    JS
  end

  # The choices that the dialog box has, in the sequence of its buttons.
  def dialog_choices
    page.evaluate_script(<<~JS)
      [].map.call(document.querySelectorAll('.mce-window .mce-foot .mce-btn'), function (button) {
        return (/mce-cama-paste-(\\w+)/.exec(button.className) || [])[1];
      })
    JS
  end

  # Clicks a button of the dialog box, and waits until the editor inserted the chosen markup.
  def choose(choice)
    page.execute_script("document.querySelector('.mce-window .mce-cama-paste-#{choice} button').click()")
    wait_for_the_choice
  end

  def press_in_dialog(key)
    page.driver.browser.action.send_keys(key).perform
    wait_for_the_choice
  end

  # The editor inserts the chosen markup in a timer, after the dialog box closes. A timer that starts
  # later runs after it.
  def wait_for_the_choice
    wait_until { !page.evaluate_script("!!document.querySelector('.mce-window')") }
    page.evaluate_async_script('setTimeout(arguments[0], 20)')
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
  # drops the href of a tag whose attributes hold the text data-mce-type, and it reads that text
  # only in lower case. Without the second attribute, TinyMCE keeps that href, so the editor does
  # not remove the later attributes of the paste. The editor of a trusted role hides that text from
  # TinyMCE. It does not do so in a tag whose first attribute with that name has the value bookmark.
  def tag_that_keeps_the_paste
    '<a href="/safe" DATA-MCE-TYPE="bookmark" data-mce-type="bookmark">kept</a>'
  end

  it 'takes the on* attributes out of pasted markup, and runs no pasted handler' do
    open_editor_as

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
    open_editor_as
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
    open_editor_as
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
    open_editor_as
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

  # At a caret in an svg element, a browser reads a style element as markup and a CDATA section as text.
  # The filter gets the paste in the form that a browser reads there. So it finds the img element of the
  # style element, and it removes the section with the img tag in its text.
  it 'reads a paste at a caret in an svg element with the rules of svg, and stores no pasted handler' do
    open_editor_as
    in_g = { content: '<p><svg><g>ab</g></svg></p>', selector: 'g' }
    image = '<img src="/favicon.ico" onmouseover="window.top.camaPasteRan = 41">'

    in_style = paste("<g><style>#{image}</style></g>", **in_g)
    hover_and_click_everything
    in_section = paste("<![CDATA[>#{image}]]>", **in_g)
    hover_and_click_everything

    expect(in_style).to eq('<p><svg><g>a<g><style></style></g>b</g></svg><img src="/favicon.ico" /></p>')
    expect(in_section).to eq('<p><svg><g>ab</g></svg></p>')
    expect(handler_ran).to be_nil
  end

  # Two steps read a paste before that listener. One keeps the first of two attributes with one name, and
  # one stores the text after a plaintext start tag. Before, they read with no element around the caret. The
  # second shape then went into the first one, and the plaintext element left the svg element.
  it 'reads a paste at a caret in an svg element as an insert there, for each way of a paste' do
    open_editor_as
    in_g = { content: '<p><svg><g>ab</g></svg></p>', selector: 'g' }
    ways = [->(markup) { paste(markup, **in_g) }, ->(markup) { paste(markup, key: true, **in_g) },
            ->(markup) { paste_command(markup, **in_g) }]

    ways.each do |way|
      expect(way.call('<circle r="1" r="2"/><rect width="1"/>'))
        .to eq('<p><svg><g>a<circle r="1"></circle><rect width="1"></rect>b</g></svg></p>')
      expect(way.call('<plaintext>abc</plaintext><rect width="1"></rect>'))
        .to eq('<p><svg><g>a<plaintext>abc</plaintext><rect width="1"></rect>b</g></svg></p>')
    end
  end

  # A page reads a script element after a p element as HTML, also in a paste at a caret in an svg element.
  # Before, the dialog box listed the script element up to a tag in its text, and the rest stayed as text.
  it 'removes the whole script element that follows a paragraph in a paste at a caret in an svg element' do
    open_editor_as

    start_paste('<p>k</p><script>var s="</p>";</script>', content: '<p><svg><g>ab</g></svg></p>', selector: 'g')
    items = dialog_items
    choose(:remove)

    expect(items).to eq(['<script>var s="</p>";</script>'])
    expect(editor_content).to eq("<p><svg><g>ab</g></svg></p>\n<p>k</p>")
  end

  # A browser uses the first of two attributes with the same name. The filter removes each copy that
  # it removes alone: each on* copy, and the href copy with a script URL.
  it 'takes each copy of a repeated on* attribute out of pasted markup' do
    open_editor_as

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
    open_editor_as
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
    open_editor_as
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
    open_editor_as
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
    open_editor_as

    content = paste('<p>pasted</p><video controls><meta itemprop="name" content="x"></video>')

    expect(content).to include('written', 'pasted', '<meta itemprop="name" content="x" />')
  end

  # A drag from another text editor of the page holds the DOM markup of that editor. There a video,
  # audio, object, embed or iframe element is a placeholder of the media plugin, with data-mce-
  # attributes. The filter makes the media element from its placeholder again, and then filters it.
  it 'keeps the media element of a pasted media placeholder, without its on* attributes' do
    open_editor_as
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

  # The editor of a trusted role gives the parser of TinyMCE a name that starts with
  # data-cama-name- for an attribute name with a special character. A page can put a name of that
  # form on the clipboard, with the codes of "onclick". The editor made an onclick attribute of it,
  # and no dialog box opened.
  it 'makes no on* attribute of a pasted attribute whose name starts with data-cama-name-' do
    open_editor_as
    name = "data-cama-name-zz-#{'onclick'.each_char.map { |char| char.ord.to_s(16) }.join('-')}"

    content = paste(%(<div #{name}="window.top.camaPasteRan = 30">pasted</div>))
    hover_and_click_everything

    expect(content).to include(%(<div #{name}="window.top.camaPasteRan = 30">pasted</div>))
    expect(content).not_to match(/\son[a-z]/i)
    expect(handler_ran).to be_nil
  end

  # TinyMCE reads a start tag as text when a "/" follows a name that it cannot read. The editor then put the
  # name into that text as it is, and a "<" of the name made a tag of its own. TinyMCE read the next tag
  # in another way than a browser, and made an onerror attribute of its name with U+00A0.
  it 'makes no handler of a pasted attribute after an element name that holds a "<"' do
    open_editor_as
    markup = '<p><i x</y><img src="/favicon.ico" alt="" onerror ="window.top.camaPasteRan=63"></p>'

    expect(on_attributes_as_a_browser_reads(markup)).to eq(['onerror '])
    content = paste(markup)
    handlers = "tinymce.get('post_content').getBody().querySelectorAll('[onerror]').length"

    expect(page.evaluate_script(handlers)).to eq(0)
    expect(on_attributes_as_a_browser_reads(content)).to eq(['onerror '])
    expect(handler_ran).to be_nil
  end

  # A browser reads one element with a long name and no attribute. The editor changed that name in two
  # ways at one place, and the text after the name went into the markup two times. TinyMCE read the
  # second copy as attributes, and the default choice of the dialog box kept them.
  it 'makes no attribute of a pasted element name that holds U+00A0 and the text data-mce-type' do
    open_editor_as
    ['x data-mce-type tabindex=0 onmouseover=window.top.camaPasteRan=61;a',
     'data-mce-type tabindex=0 autofocus onfocus=window.top.camaPasteRan=62;a'].each do |name|
      content = paste("<div><#{name}>text</div><p onclick=\"x()\">item</p>")
      hover_and_click_everything

      expect(content).to include("<div><#{name.downcase}>text</#{name.downcase}></div>")
      expect(on_attributes_as_a_browser_reads(content)).to be_empty
      expect(handler_ran).to be_nil
    end
  end

  # A media placeholder from another editor has the mark of that editor in the name that it keeps
  # for such an attribute.
  it 'keeps an attribute name with a special character of a pasted media placeholder from another editor' do
    open_editor_as
    markup = page.evaluate_script(<<~JS)
      (function () {
        var editor = tinymce.get('post_content');
        editor.setContent('<p><video src="x.mp4" width="300" height="150" @play="p"></video></p>');
        return editor.getBody().innerHTML.replace(/data-cama-name-[0-9a-z]+-/, 'data-cama-name-zz9-');
      })()
    JS

    expect(markup).to include('data-mce-p-data-cama-name-zz9-40-70-6c-61-79="p"')
    expect(paste(markup)).to include('<video src="x.mp4" width="300" height="150"', '@play="p"')
    # The kept paste goes into the document as it came, and the save puts the name back.
    expect(paste("#{markup}<p onclick=\"x()\">item</p>", choice: :keep))
      .to include('<video src="x.mp4" width="300" height="150" @play="p">', '<p onclick="x()">item</p>')
  end

  # The DOM markup of an editor holds helper elements with a data-mce-bogus attribute. Examples are
  # the marks of the "Show invisible characters" command and of the search, and the resize handles.
  # The parser of the editor removes such an element and keeps its content. It removes the element
  # with its content when the value is "all", or when the content is raw text.
  it 'takes the helper elements of an editor out of pasted markup, as the editor does' do
    open_editor_as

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
    open_editor_as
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
    open_editor_as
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
    open_editor_as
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
    open_editor_as

    expect(paste('<a href="/safe" href="/other">link</a>')).to include('<a href="/safe">link</a>')
    expect(paste('<p title="first" title="second">text</p>')).to include('<p title="first">text</p>')
    expect(paste('<div class="first" class="second">text</div>')).to include('<div class="first">text</div>')
  end

  # The paste plugin gives a paste with a mark of Word, such as the class MsoNormal, to its Word
  # filter first. That filter wrote the last of two attributes with one name.
  it 'keeps the first of two attributes with one name in a paste with a mark of Word' do
    open_editor_as
    markup = '<a href="/safe" href="/other" class="MsoNormal">link</a>'

    expect(paste(markup)).to include('<a href="/safe">link</a>')
    expect(paste_command(markup)).to include('<a href="/safe">link</a>')
  end

  # The paste plugin removes a list mark of Word and a final br element with expressions on the
  # text of the paste. So the editor changes only the tag that has the two attributes.
  it 'leaves the other markup of a paste with two attributes with one name as it was' do
    open_editor_as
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
    open_editor_as
    markup = '<a href="/safe" href="/other" class="MsoNormal">link</a><style><b x=1 x=2></style>'

    expect(paste(markup)).to include('<a href="/safe">link</a>')
  end

  # TinyMCE drops the href of an element whose attributes hold the text data-mce-type. Without the
  # second title attribute, TinyMCE keeps that href. So the editor does not change this paste.
  it 'leaves a paste as it was when the parser of TinyMCE reads the changed markup in another way' do
    open_editor_as

    content = paste('<a href="/safe" title="a" title="data-mce-type" class="MsoNormal">link</a>')

    expect(content).to include('link')
    expect(content).not_to include('<a')
  end

  # An expression of the editor took very long for a tag that the paste leaves open.
  it 'pastes markup with a tag that the markup leaves open' do
    open_editor_as

    expect(paste("<p>pasted</p><a#{' x' * 22}")).to include('pasted')
  end

  # The parser of TinyMCE raises an error for a tag with the name "constructor". The paste plugin
  # then gets the paste as it was.
  it 'gives the paste plugin a paste as it was when the parser of TinyMCE raises an error' do
    open_editor_as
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
    open_editor_as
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
    open_editor_as

    content = paste('<table class=MsoNormal><tr><td width=1 width=2/>x</tr></table>')

    expect(content).to include('<td width="1">')
    expect(content).not_to include('width="2')
  end

  # A "/" in a later attribute can be the first "/" of the tag. Without that attribute, the "/" at
  # the end of the tag is the first one, and the parser of TinyMCE reads an empty element. So the
  # editor puts a space after that "/".
  it 'keeps a tag open when it removes a later attribute with the first "/" of the tag' do
    open_editor_as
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
    open_editor_as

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
    open_editor_as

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
    open_editor_as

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
    open_editor_as

    content = paste('<a href="/safe" <img> href="/other" class="MsoNormal">link</a>')

    expect(content).to include('<a href="/other">link</a>')
  end

  # The Word filter of the paste plugin skips the content of an element with data-mce-bogus="all".
  # The editor reads that content. For the editor, the processing instruction there ends in the br
  # tag, so the a tag is a part of that instruction.
  it 'keeps the last attribute of a tag after an element with data-mce-bogus all (intended)' do
    open_editor_as

    content = paste('<p class="MsoNormal">k</p><div data-mce-bogus="all"><?x ]]></div>' \
                    '<a href="/safe" href="/other">link</a><br/>')

    expect(content).to include('<a href="/other">link</a>')
  end

  # A browser uses the first of two href attributes, which is a script URL here. So the filter
  # removes the script URL, and the later address does not take its place.
  it 'removes each later attribute when the first one is a script URL' do
    open_editor_as

    content = paste('<a href="javascript:alert(1)" href="/other">link</a>')

    expect(content).to include('<a>link</a>')
    expect(content).not_to include('/other', 'javascript')
  end

  # The paste plugin parses a paste with a parser of its own, which has the URL filter of TinyMCE.
  # The setup of Camaleon turns that filter off only for the parser and the serializer of the editor.
  it 'removes a data: URL that is no image from pasted markup' do
    open_editor_as
    markup = '<p><a href="data:text/html,x">link</a></p>'

    expect(paste(markup)).to include('<a>link</a>')
    expect(paste_command(markup)).to include('<a>link</a>')
  end

  # A placeholder of the media plugin holds the attributes of its media element in data-mce-p-
  # attributes. The filter makes the media element from the first copy of each attribute.
  it 'keeps the first of two attributes with one name of a pasted media placeholder' do
    open_editor_as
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
    open_editor_as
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
    open_editor_as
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
    open_editor_as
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
    open_editor_as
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
    open_editor_as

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
    open_editor_as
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
    wait_until { dialog_open? }
    choose(:remove)
    wait_until { page.evaluate_script("tinymce.get('post_content').getContent()").include?('copied') }
    move_mouse_over_editor_text('text')

    expect(page.evaluate_script("tinymce.get('post_content').getContent()")).not_to include('onmouseover')
    expect(handler_ran).to be_nil
  end

  describe 'the dialog box before a paste with an item that can run code' do
    let(:div) { '<div class="box" onmouseover="window.top.camaPasteRan = 40">div</div>' }

    it 'opens for an on* attribute that the editor keeps, and inserts nothing before the choice' do
      open_editor_as

      start_paste("<p>pasted</p>#{div}")

      expect(dialog_open?).to be(true)
      expect(dialog_items).to eq(['<div onmouseover="window.top.camaPasteRan = 40">'])
      expect(dialog_choices).to eq(%w[remove keep cancel])
      expect(editor_content).to eq('<p>written</p>')
    end

    it 'does not open for a paste with nothing to remove' do
      open_editor_as

      start_paste('<p class="a">pasted</p>')

      expect(dialog_open?).to be(false)
      expect(editor_content).to include('<p class="a">pasted</p>')
    end

    it 'shows each item that the default button removes' do
      open_editor_as

      start_paste("#{div}<img src=\"x.png\" alt=\"\" onerror=\"x()\"><p><a href=\"javascript:y()\">link</a></p>" \
                  '<form action="javascript:z()"><button>go</button></form>')

      expect(dialog_items).to eq(['<div onmouseover="window.top.camaPasteRan = 40">', '<img onerror="x()">',
                                  '<a href="javascript:y()">', '<form action="javascript:z()">'])
    end

    it 'shows the items of one element in the sequence of its attributes' do
      open_editor_as

      start_paste('<p>pasted</p><div onclick="a()" title="t" onmouseover="b()">div</div>')

      expect(dialog_items).to eq(['<div onclick="a()">', '<div onmouseover="b()">'])
    end

    # A comment and the helper element of an editor can hide markup from the editor. The dialog box shows
    # them with their text. The editor of a trusted role reads the paste as a browser reads it (below).
    # A div start tag ends a style element of svg for a browser. So the dialog box shows that div element
    # as an item of its own, and not as text of the style element.
    it 'shows a comment, an element after a style element of svg and a helper element that holds an item' do
      open_editor_as_writer

      start_paste('<p>pasted</p><!---><div onmouseover="b()">hidden</div>-->' \
                  '<video controls><svg><style><div onmouseover="c()">x</div></style></svg></video>' \
                  '<p a="b"><i id="x" data-mce-bogus="all"><b onclick="d()">x</b></i></p>')

      expect(dialog_items).to eq(['<!---><div onmouseover="b()">hidden</div>-->', '<div onmouseover="c()">',
                                  '<i id="x" data-mce-bogus="all"><b onclick="d()">x</b></i>'])
    end

    # A browser reads the markup after "<!--->" as markup. In an svg element, it reads a style element as
    # an element with content, and moves a div element out of it. The editor of a trusted role shows the
    # elements that a browser makes of the paste.
    it 'shows the elements that a browser makes of a comment and of a style element in an svg element' do
      open_editor_as

      start_paste('<p>pasted</p><!---><div onmouseover="b()">hidden</div>-->' \
                  '<video controls><svg><style><div onmouseover="c()">x</div></style></svg></video>')

      expect(dialog_items).to eq(['<div onmouseover="b()">', '<div onmouseover="c()">'])
    end

    # The filter removes the on* attribute of a raw text element before its text removes the element.
    it 'shows a removed raw text element with its on* attribute' do
      open_editor_as

      start_paste('<p>pasted</p><style onload="a()">p{} a<b</style>')

      expect(dialog_items).to eq(['<style onload="a()">p{} a<b</style>'])
    end

    # The parser of TinyMCE removes the on* attributes of a tag that holds the text data-mce-type.
    # The filter then found no item in such a tag. The editor of a trusted role hides that text
    # from the parser.
    it 'shows an on* attribute of a tag that holds the text data-mce-type, for a trusted role' do
      open_editor_as
      start_paste('<p><a href="/x" title="the data-mce-type attribute" onclick="go()">link</a></p>')

      expect(dialog_items).to eq(['<a onclick="go()">'])
      choose(:keep)
      expect(editor_content).to include('<a href="/x" title="the data-mce-type attribute" onclick="go()">link</a>')
    end

    # TinyMCE read an element with a data-mce-type attribute as its own, and removed its on*
    # attributes before the filter. The editor of a trusted role removes that attribute first.
    it 'shows an on* attribute of an element with a data-mce-type attribute, for a trusted role' do
      open_editor_as
      start_paste('<p><a href="/x" data-mce-type="x" onclick="go()">pasted</a></p>')

      expect(dialog_items).to eq(['<a onclick="go()">'])
      choose(:keep)
      expect(editor_content).to include('<a href="/x" onclick="go()">pasted</a>')
    end

    # An attribute of an editor, such as data-mce-selected, and a helper element with no item are
    # no items. The filter removes them with no question.
    it 'does not open for a paste that holds only attributes and helper elements of an editor' do
      open_editor_as

      start_paste('<p data-mce-selected="1">pasted <span data-mce-bogus="1">mark</span></p>' \
                  '<div id="mceResizeHandlenw" data-mce-bogus="all">gone</div>')

      expect(dialog_open?).to be(false)
      expect(editor_content).to include('<p>pasted mark</p>')
      expect(editor_content).not_to match(/data-mce|gone/)
    end

    it 'shows the items of media content, and a script element with its text' do
      open_editor_as

      start_paste('<video controls><source src="x.mp4" onerror="a()"><script src="/x.js">track()</script>' \
                  '<base href="https://other.example/"><meta http-equiv="refresh" content="0;url=/x">' \
                  '<iframe srcdoc="&lt;b&gt;x&lt;/b&gt;"></iframe></video>')

      expect(dialog_items).to eq(['<source onerror="a()">', '<script src="/x.js">track()</script>',
                                  '<base href="https://other.example/">',
                                  '<meta http-equiv="refresh" content="0;url=/x">', '<iframe srcdoc="<b>x</b>">'])
    end

    # The dialog box is in the admin page. An item must not become markup there.
    it 'shows an item that holds markup as text, and runs no handler of it' do
      open_editor_as

      start_paste(%(<div onclick="x('<img src=x.png onerror=window.top.camaPasteRan=43>')">div</div>))

      expect(dialog_items).to eq([%(<div onclick="x('<img src=x.png onerror=window.top.camaPasteRan=43>')">)])
      made = page.evaluate_script("document.querySelectorAll('.mce-window img, .mce-window [onerror]').length")
      expect(made).to eq(0)
      sleep 0.3
      expect(handler_ran).to be_nil
    end

    it 'opens for a drop of dragged markup, and a cancel leaves the content as it was' do
      open_editor_as
      page.execute_script(<<~JS, "<p>dropped</p>#{div}")
        var editor = tinymce.get('post_content');
        editor.setContent('<p>written here</p>');
        var box = editor.getBody().firstChild.getBoundingClientRect();
        var data = new DataTransfer();
        data.setData('text/html', arguments[0]);
        editor.getBody().dispatchEvent(new DragEvent('drop', { dataTransfer: data, clientX: box.left + 20, clientY: box.top + 5, bubbles: true, cancelable: true }));
      JS
      wait_until { dialog_open? }

      choose(:cancel)

      expect(editor_content).to eq('<p>written here</p>')
    end

    it 'opens for the paste command, which returns before the insert' do
      open_editor_as

      content = page.evaluate_script(<<~JS, div)
        (function (markup) {
          var editor = tinymce.get('post_content');
          editor.setContent('<p>written</p>');
          editor.execCommand('mceInsertClipboardContent', false, { content: markup });
          return editor.getContent();
        })(arguments[0])
      JS

      expect(dialog_open?).to be(true)
      expect(content).to eq('<p>written</p>')
    end

    it 'inserts no other paste while it is open' do
      open_editor_as
      start_paste(div)

      page.execute_script(<<~JS)
        tinymce.get('post_content').execCommand('mceInsertClipboardContent', false, { content: '<p>second</p>' });
      JS

      expect(page.evaluate_script("document.querySelectorAll('.mce-window').length")).to eq(1)
      expect(editor_content).to eq('<p>written</p>')
      choose(:cancel)
      expect(editor_content).to eq('<p>written</p>')
    end

    # A paste filter of a page runs before the listener of Camaleon and can cancel a paste. The
    # editor inserts nothing of that paste, so the dialog box has nothing to ask.
    it 'does not open for a paste that an earlier paste filter cancelled' do
      open_editor_as
      start_editor_again('settings.paste_preprocess = function (plugin, args) { args.preventDefault(); };')

      start_paste(div)

      expect(dialog_open?).to be(false)
      expect(editor_content).to eq('<p>written</p>')
    end

    # A theme with no window manager cannot open the dialog box. The editor then kept its mark of
    # an open dialog box, and inserted no later paste.
    it 'inserts a later paste after a dialog box that could not open' do
      open_editor_as
      page.execute_script(<<~JS)
        var manager = tinymce.get('post_content').windowManager, open = manager.open;
        manager.open = function () { manager.open = open; throw new Error('no window manager'); };
      JS
      start_paste(div)

      expect(dialog_open?).to be(false)
      expect(paste('<p>second</p>')).to include('second')
    end

    # The paste plugin gives a paste with a mark of Word to its Word filter before the paste
    # event. That filter removes each item, so the dialog box has nothing to ask.
    it 'does not open for a paste that the paste plugin reads as content of Word' do
      open_editor_as

      start_paste('<p class="MsoNormal" onclick="window.top.camaPasteRan = 47">word</p><script>x()</script>')

      expect(dialog_open?).to be(false)
      expect(editor_content.delete("\n")).to eq('<p>written</p><p>word</p>')
    end

    # The keys come from the JavaScript. For a key that is not in the locale files, the JavaScript
    # shows its English default with no error. So the example compares the keys.
    it 'shows its strings in the admin language' do
      script = Rails.root.join('../../app/assets/javascripts/camaleon_cms/admin/_data.js').read
      keys = script.scan(/\blabel\('(\w+)'/).flatten.uniq
      expect(keys.size).to eq(7)
      files = Rails.root.glob('../../config/locales/camaleon_cms/admin/js/*.yml')
      expect(files).not_to be_empty
      files.each do |file|
        strings = YAML.load_file(file).values.first.dig('camaleon_cms', 'admin', 'js') || {}
        expect(strings['paste']&.keys).to match_array(keys), file.to_s
        # The message of a format command that stops with an error.
        expect(strings['editor']&.keys).to eq(['format_failed']), file.to_s
      end
      CamaleonCms::Site.first.set_admin_language('de')
      open_editor_as

      start_paste(div)

      expect(page).to have_css('.mce-window .mce-title', text: 'Einfügen mit Code')
      expect(page).to have_css('.mce-window .mce-cama-paste-remove', text: 'Ohne sie einfügen')
      expect(page).to have_css('.mce-window .mce-cama-paste-keep', text: 'Behalten')
      expect(page).to have_css('.mce-window .mce-cama-paste-cancel', text: 'Abbrechen')
    end

    # The settings of a menu item show a text editor in a Bootstrap modal.
    def open_editor_in_a_modal
      open_editor_as
      page.execute_script(<<~JS)
        $('<div class="modal" id="paste_modal"><div class="modal-dialog"><div class="modal-content">' +
          '<div class="modal-body"><textarea id="modal_editor"></textarea></div></div></div></div>')
          .appendTo('body').modal('show');
        tinymce.init(cama_get_tinymce_settings({ selector: '#modal_editor' }));
      JS
      wait_until { page.evaluate_script("!!(tinymce.get('modal_editor') && tinymce.get('modal_editor').initialized)") }
    end

    it 'opens for an editor in a Bootstrap modal, and leaves the modal open' do
      open_editor_in_a_modal

      start_paste(div, editor: 'modal_editor')
      expect(dialog_choices).to eq(%w[remove keep cancel])
      press_in_dialog(:enter)

      expect(editor_content('modal_editor')).to include('<div class="box">div</div>')
      expect(page.evaluate_script("$('#paste_modal').hasClass('in')")).to be(true)
    end

    # Bootstrap closes a modal at the Escape key. The key must close only the dialog box.
    it 'cancels with the Escape key for an editor in a Bootstrap modal, and leaves the modal open' do
      open_editor_in_a_modal

      start_paste(div, editor: 'modal_editor')
      press_in_dialog(:escape)

      expect(editor_content('modal_editor')).not_to include('<div class="box">div</div>')
      expect(page.evaluate_script("$('#paste_modal').hasClass('in')")).to be(true)
    end
  end

  describe 'the default choice of the dialog box' do
    it 'pastes without the items at the place of the paste, as one undo step' do
      open_editor_as
      page.execute_script(<<~JS, '<div onclick="window.top.camaPasteRan = 44">pasted</div>')
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p><p>two</p>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.focus();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: arguments[0] });
      JS

      choose(:remove)
      hover_and_click_everything

      expect(editor_content.delete("\n")).to eq('<p>one</p><div>pasted</div><p>two</p>')
      expect(handler_ran).to be_nil
      page.execute_script("tinymce.get('post_content').undoManager.undo()")
      expect(editor_content.delete("\n")).to eq('<p>one</p><p>two</p>')
    end

    # The paste filter reads the paste with a parser of TinyMCE. After the end tag of a code element
    # in a pre element, that parser made one space of each line feed and each indent.
    it 'keeps the lines of a pasted pre element that holds a code element, for a trusted role' do
      open_editor_as
      start_paste(%(<pre onclick="x()">  a\n<code>b</code>\nc\n  d\n</pre>))
      wait_until { dialog_open? }

      expect(dialog_items).to eq(['<pre onclick="x()">'])
      choose(:remove)
      expect(editor_content).to include("<pre>  a\n<code>b</code>\nc\n  d\n</pre>")
    end

    # The paste filter writes a paste again when it removes an item. Its parser then made one line
    # of the lines of markup that goes into a pre element.
    it 'keeps the lines of markup that goes into a pre element, without the items' do
      open_editor_as
      page.execute_script(<<~JS, %(<span class="k" onclick="x()">l1\n  l2</span>\nl3))
        var editor = tinymce.get('post_content');
        editor.setContent('<pre>ab</pre>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        editor.execCommand('mceInsertClipboardContent', false, { content: arguments[0] });
      JS
      choose(:remove)

      expect(editor_content).to eq("<pre>a<span class=\"k\">l1\n  l2</span>\nl3b</pre>")
    end

    # A paste with div elements becomes lines in a pre element, and the lines do not hold the tags
    # of those elements. The dialog box still shows an item of such a tag.
    it 'shows an item of a div tag of a paste that becomes lines in a pre element' do
      open_editor_as
      page.execute_script(<<~JS, %(<div class="a" onclick="x()">l1</div><div>  l2</div>))
        var editor = tinymce.get('post_content');
        editor.setContent('<pre>ab</pre>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        editor.execCommand('mceInsertClipboardContent', false, { content: arguments[0] });
      JS

      expect(dialog_items).to eq(['<div onclick="x()">'])
      choose(:remove)
      expect(editor_content).to eq("<pre>al1\n  l2b</pre>")
    end

    # A paste that opens no dialog box replaces the selected text, also with nothing.
    it 'inserts nothing and keeps a selected text when the filter leaves nothing of the paste' do
      open_editor_as
      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p><p>two</p>');
        editor.focus();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.execCommand('mceInsertClipboardContent', false, { content: '<script>x()</script>' });
      JS

      choose(:remove)

      expect(editor_content.delete("\n")).to eq('<p>one</p><p>two</p>')
    end

    # Chrome puts a meta element with the charset before copied markup, and the paste plugin removes
    # each meta element. With that element in the filtered paste, the default choice deleted the
    # selected text.
    it 'inserts nothing and keeps a selected text when the filter leaves only a meta element or white space' do
      open_editor_as

      ["<meta charset='utf-8'><script>x()</script>", "<!-- comment -->\n"].each do |markup|
        page.execute_script(<<~JS, markup)
          var editor = tinymce.get('post_content');
          editor.setContent('<p>one</p><p>two</p>');
          editor.focus();
          editor.selection.select(editor.getBody().firstChild, true);
          editor.execCommand('mceInsertClipboardContent', false, { content: arguments[0] });
        JS

        choose(:remove)

        expect(editor_content.delete("\n")).to eq('<p>one</p><p>two</p>')
      end
    end

    it 'is the choice of the Enter key' do
      open_editor_as
      start_paste('<div onclick="x()">pasted</div>')

      press_in_dialog(:enter)

      expect(editor_content).to include('<div>pasted</div>')
    end

    # The parser of TinyMCE stops with an error for an li element before a ul element with no
    # content. That error left the dialog box open after the default choice.
    it 'closes the dialog box when the parser of TinyMCE cannot read the filtered paste' do
      open_editor_as
      start_paste('<li>a</li><ul><script>x()</script></ul>')

      choose(:remove)

      expect(editor_content).to include('<li>a</li>')
    end

    # The editor of a trusted role keeps an element that holds a block. The default choice removes
    # only the items of that element.
    it 'keeps an element that holds a block, without its items, for a trusted role' do
      open_editor_as

      content = paste('<a href="/x" class="card" onclick="c()"><div class="body">card</div></a>')

      expect(content.delete("\n")).to include('<a href="/x" class="card"><div class="body">card</div></a>')
    end

    # The parser of TinyMCE reads only letters, digits, "_", ":" and "-" in an attribute name. The
    # editor of a trusted role keeps each other name, also in a paste.
    it 'keeps an attribute name with other characters, without the items, for a trusted role' do
      open_editor_as

      content = paste('<div @click="go()" onclick="h()" x-on:a.b="c">pasted</div>')

      expect(content.delete("\n")).to include('<div @click="go()" x-on:a.b="c">pasted</div>')
      expect(paste('<div @click="go()" :k="1">no item</div>')).to include('<div @click="go()" :k="1">no item</div>')
    end
  end

  # The start tag pattern of TinyMCE can end a quoted value at its first ">". It does so when only
  # one white-space character stands between the value and the end of the tag. The editor of a
  # trusted role reads such a tag as a browser reads it.
  it 'keeps the attributes of a pasted start tag with a ">" in a quoted value, for a trusted role' do
    open_editor_as
    kept = '<div @click="go()" :class="{ open: n &gt; 0 }">pasted</div>'

    expect(paste('<div @click="go()" :class="{ open: n > 0 }" >pasted</div>')).to include(kept)
    expect(paste('<div @click="go()" onclick="h()" :class="{ open: n > 0 }" >pasted</div>')).to include(kept)
    expect(paste('<div a"b title="x>y" >pasted</div>')).to include('<div a"b="" title="x&gt;y">pasted</div>')
  end

  # The editor removes the later attributes of a paste before the paste plugin reads it. For the
  # parser of TinyMCE, "@click.outside" and "@click" are two attributes with the name "click". The
  # editor of a trusted role keeps both names, so it must not remove the second one.
  it 'keeps two attribute names that share a part in a paste, for a trusted role' do
    open_editor_as
    alpine = '<div @click.outside="open = false" @click="open = true">pasted</div>'
    with_item = '<p onclick="h()" x-on:click.prevent="a()" x-on:click.away="b()">kept</p>'

    expect(paste(alpine)).to include(alpine)
    expect(paste(with_item, choice: :keep)).to include(with_item)
    expect(paste('<div @a="1" @a="2" title="t">first</div>')).to include('<div @a="1" title="t">first</div>')
  end

  describe 'the cancel choice of the dialog box' do
    it 'inserts nothing' do
      open_editor_as

      expect(paste('<div onclick="x()">pasted</div>', choice: :cancel)).to eq('<p>written</p>')
    end

    it 'is the choice of the Escape key' do
      open_editor_as
      start_paste('<div onclick="x()">pasted</div>')

      press_in_dialog(:escape)

      expect(editor_content).to eq('<p>written</p>')
    end
  end

  describe 'the keep choice of the dialog box' do
    it 'keeps an attribute name with other characters beside the items' do
      open_editor_as

      content = paste('<div @click="go()" onclick="h()">pasted</div>', choice: :keep)

      expect(content).to include('<div @click="go()" onclick="h()">pasted</div>')
    end

    it 'keeps the on* attributes that the dialog box showed' do
      open_editor_as

      content = paste('<div onclick="a()">div</div><p><a href="/x" onclick="b()">link</a></p>', choice: :keep)

      expect(content).to include('<div onclick="a()">div</div>', '<a href="/x" onclick="b()">link</a>')
    end

    it 'keeps a script in media content' do
      open_editor_as

      content = paste('<video controls><source src="x.mp4" onerror="a()"><script>track()</script></video>',
                      choice: :keep)

      expect(content).to include('<source src="x.mp4" onerror="a()"><script>track()</script>')
    end

    # The keep button inserts the markup as it came to the filter. The code does not judge it: the
    # choice is of the author. The editor of a trusted role keeps each element and each attribute.
    it 'keeps the paste as it came, also what the paste plugin removes' do
      open_editor_as

      content = paste('<div onclick=a()>div</div><p><img src="/favicon.ico" alt="" onerror="b()">' \
                      '<a href="javascript:c()">link</a></p><meta itemprop="name" content="x">', choice: :keep)

      expect(content).to include('<div onclick="a()">div</div>', '<img src="/favicon.ico" alt="" onerror="b()" />',
                                 '<a href="javascript:c()">link</a>', '<meta content="x" itemprop="name" />')
    end

    # The filters of the TinyMCE paste plugin run before the listener of Camaleon. In Chrome, one of
    # them removes each style attribute of a paste. A kept paste is the markup of the paste event.
    it 'keeps the style attributes, which a filter of the paste plugin removes' do
      open_editor_as
      markup = '<div onclick="a()" style="color: red;">div</div>'

      expect(paste(markup, choice: :keep)).to include('<div onclick="a()" style="color: red;">div</div>')
      expect(paste(markup)).to include('<div>div</div>')
    end

    # Chrome puts a meta element with the charset before copied markup. The keep button removes
    # nothing, so a kept paste stores that element (intended).
    it 'keeps the meta element that a browser puts before copied markup' do
      open_editor_as
      markup = '<meta charset="utf-8"><div onclick="a()">div</div>'

      expect(paste(markup, choice: :keep)).to include('<meta charset="utf-8" />', '<div onclick="a()">div</div>')
      expect(paste(markup)).not_to include('<meta')
    end

    # A page can turn the URL filter of TinyMCE on. That filter then also reads a kept paste.
    it 'keeps no script URL of a kept paste on a page that gives allow_script_urls: false' do
      open_editor_as
      start_editor_again('settings.allow_script_urls = false;')

      content = paste('<p onclick="a()"><a href="javascript:b()">link</a></p>', choice: :keep)

      expect(content).to include('<p onclick="a()"><a>link</a></p>')
    end

    # A page can turn the HTML filter of the media plugin on. That filter then also reads a kept paste.
    it 'keeps no script in a media element of a kept paste on a page that gives media_filter_html: true' do
      open_editor_as
      start_editor_again('settings.media_filter_html = true;')
      markup = '<p onclick="a()">pasted</p><video controls><source src="x.mp4"><script>track()</script></video>'

      content = paste(markup, choice: :keep)

      expect(content).to include('<p onclick="a()">pasted</p>', '<source src="x.mp4" />')
      expect(content).not_to include('<script')
    end

    # The editor removes the later attributes of a paste before the paste event, so a kept paste
    # holds only the first one.
    it 'keeps only the first of two attributes with one name in a kept paste' do
      open_editor_as

      content = paste('<div onclick="a()" title="first" title="second">kept</div>', choice: :keep)

      expect(content).to include('<div onclick="a()" title="first">kept</div>')
    end

    # The parser of TinyMCE reads a character reference with no ";" in another way than a browser.
    # The filter gets the paste with each such reference written again. So the dialog box shows
    # the value that a kept paste holds.
    it 'shows a character reference as a browser reads it, and keeps the same value' do
      open_editor_as
      start_paste('<div onclick="&#97lert(1)">x</div>')

      expect(dialog_items).to eq(['<div onclick="alert(1)">'])
      choose(:keep)
      expect(editor_content).to include('<div onclick="alert(1)">x</div>')
    end

    it 'pastes each other value as a browser reads it, without the items' do
      open_editor_as

      expect(paste('<div onclick="x()" title="Tom &amp Jerry">x</div>'))
        .to include('<div title="Tom &amp; Jerry">x</div>')
    end

    it 'keeps the paste as the paste event gave it, before the paste_preprocess filter of a page' do
      open_editor_as
      start_editor_again(<<~JS)
        settings.paste_preprocess = function (plugin, args) { args.content = args.content.replace('div<', 'changed<'); };
      JS
      markup = '<p>pasted</p><div onclick="a()">div</div>'

      expect(paste(markup, choice: :keep)).to include('<div onclick="a()">div</div>')
      expect(paste(markup)).to include('<div>changed</div>')
    end

    it 'inserts the kept paste at the place of the paste, as one undo step' do
      open_editor_as
      page.execute_script(<<~JS, '<div onclick="a()">pasted</div>')
        var editor = tinymce.get('post_content');
        editor.setContent('<p>one</p><p>two</p>');
        editor.undoManager.clear();
        editor.undoManager.add();
        editor.focus();
        editor.selection.select(editor.getBody().firstChild, true);
        editor.selection.collapse(false);
        editor.execCommand('mceInsertClipboardContent', false, { content: arguments[0] });
      JS

      choose(:keep)

      expect(editor_content.delete("\n")).to eq('<p>one</p><div onclick="a()">pasted</div><p>two</p>')
      page.execute_script("tinymce.get('post_content').undoManager.undo()")
      expect(editor_content.delete("\n")).to eq('<p>one</p><p>two</p>')
    end

    it 'keeps a comment, which the dialog box showed with its text' do
      open_editor_as
      # TinyMCE pastes markup with only p, div, br and span elements as plain text, without a comment.
      markup = '<p>pasted <b>x</b></p><!-- a note -->'

      start_paste(markup)

      expect(dialog_items).to eq(['<!-- a note -->'])
      choose(:keep)
      expect(editor_content).to include('pasted', '<!-- a note -->')
      expect(paste(markup)).not_to include('<!--')
    end

    # A browser reads the markup after "<!--->" as markup. The editor of a trusted role reads the paste in
    # the same way, so the dialog box shows that markup as an element.
    it 'shows the markup after a comment start as a browser reads it, and the keep choice pastes it' do
      open_editor_as
      markup = '<div onclick="a()">shown</div><!---><div onmouseover="b()">hidden</div>-->'

      start_paste(markup)

      expect(dialog_items).to eq(['<div onclick="a()">', '<div onmouseover="b()">'])
      choose(:keep)
      expect(editor_content).to include('<div onclick="a()">shown</div>', '<div onmouseover="b()">hidden</div>')
      expect(paste(markup)).not_to match(/onclick|onmouseover|<!--/)
    end

    it 'keeps a script element whose text holds markup, which the dialog box showed with its text' do
      open_editor_as
      markup = '<video controls><source src="x.mp4" onerror="a()"><script>if (a < b) track("<b>")</script></video>'

      start_paste(markup)

      expect(dialog_items).to eq(['<source onerror="a()">', '<script>if (a < b) track("<b>")</script>'])
      choose(:keep)
      expect(editor_content).to include('<source src="x.mp4" onerror="a()"><script>if (a < b) track("<b>")</script>')
      expect(paste(markup)).not_to match(/script|onerror/)
    end

    it 'keeps a data: URL of a use element, which the dialog box showed' do
      open_editor_as
      markup = '<video controls><svg><use href="data:image/svg+xml,x#x"></use></svg></video>'

      start_paste(markup)

      expect(dialog_items).to eq(['<use href="data:image/svg+xml,x#x">'])
      choose(:keep)
      expect(editor_content).to include('<use href="data:image/svg+xml,x#x">')
      expect(paste(markup)).not_to include('data:')
    end

    # A kept paste goes in as content. No paste filter of TinyMCE, of the page or of a plugin reads
    # it, also not the listener of camaleon_editor that removes pasted scripts.
    it 'gives the kept paste to no later paste listener and to no paste_postprocess filter' do
      open_editor_as
      start_editor_again(<<~JS)
        settings.paste_postprocess = function (plugin, args) { window.camaPostProcess = args.node.innerHTML; };
        settings.init_instance_callback = function (editor) {
          editor.on('PastePreProcess', function (e) { e.content = e.content.replace(/<script[^]*?<\\/script>/g, ''); });
        };
      JS

      content = paste('<p>pasted</p><div onclick="a()">div</div><script>track()</script>', choice: :keep)

      expect(content).to include('pasted', '<div onclick="a()">div</div>', '<script>track()</script>')
      expect(page.evaluate_script('window.camaPostProcess')).to be_nil
    end
  end

  describe 'the paste filters that run after the filter of Camaleon' do
    # A plugin can add a paste listener after the listener of Camaleon, as camaleon_editor does to
    # remove pasted scripts. That listener reads the filtered markup.
    it 'gives the filtered markup to a later paste listener and to the paste_postprocess filter' do
      open_editor_as
      start_editor_again(<<~JS)
        settings.paste_postprocess = function (plugin, args) { window.camaPostProcess = args.node.innerHTML; };
        settings.init_instance_callback = function (editor) {
          editor.on('PastePreProcess', function (e) { window.camaPasteAfter = e.content; e.content += '<p>later</p>'; });
        };
      JS

      content = paste('<p>pasted</p><div onclick="a()">div</div>')

      expect(page.evaluate_script('window.camaPasteAfter')).to eq('<p>pasted</p><div>div</div>')
      expect(page.evaluate_script('window.camaPostProcess')).to include('<div>div</div>', 'later')
      expect(content).to include('pasted', '<div>div</div>', 'later')
    end

    # The editor of a trusted role gives the parser of TinyMCE another name for an attribute name
    # such as "@click". A later paste listener reads that name, also in a paste with nothing to
    # remove. The content holds the name of the author.
    it 'gives a later paste listener the data-cama-name- name of a paste with nothing to remove' do
      open_editor_as
      start_editor_again(<<~JS)
        settings.init_instance_callback = function (editor) {
          editor.on('PastePreProcess', function (e) { window.camaPasteAfter = e.content; });
        };
      JS

      content = paste('<p class="a" @click="go()">pasted</p>')

      expect(page.evaluate_script('window.camaPasteAfter'))
        .to match(%r{\A<p class="a" data-cama-name-[0-9a-z]+-40-63-6c-69-63-6b="go\(\)">pasted</p>\z})
      expect(content).to include('<p class="a" @click="go()">pasted</p>')
    end

    # While the dialog box is open, the editor inserts no other paste. A later paste listener still
    # reads that paste, so the filter must run first.
    it 'gives the filtered markup of a paste that the open dialog box refuses to a later paste listener' do
      open_editor_as
      start_editor_again(<<~JS)
        settings.init_instance_callback = function (editor) {
          editor.on('PastePreProcess', function (e) { window.camaPasteAfter = e.content; });
        };
      JS
      start_paste('<div onclick="a()">div</div>')

      page.execute_script(<<~JS)
        tinymce.get('post_content').execCommand('mceInsertClipboardContent', false, { content: '<p>second <b onclick="z()">x</b></p>' });
      JS

      expect(page.evaluate_script('window.camaPasteAfter')).to eq('<p>second <b>x</b></p>')
      choose(:cancel)
      expect(editor_content).to eq('<p>written</p>')
    end
  end

  # The paste filter got the markup with no comment of the editor. So a paste with an item lost the
  # white space that those comments keep.
  it 'keeps the white space beside a style element and before a block in a paste with an item' do
    open_editor_as

    expect(paste('<p onclick="x()">a <style>s{}</style> b</p>')).to include('<p>a <style>s{}</style> b</p>')
    expect(paste("<pre>a\n<div>x</div></pre><b onclick=\"x()\">k</b>")).to include("<pre>a\n<div>x</div></pre>")
  end

  # A kept handler can run in the editor before any save scan, with the session of the author. So the
  # dialog box has no keep button for a role that the save scan does not trust.
  describe 'the keep button and the role of the user' do
    # An editor on a page that does not tell if the role is trusted.
    def add_editor_without_mark
      page.execute_script(<<~JS)
        $('<textarea id="unmarked_editor"></textarea>').appendTo('body');
        tinymce.init(cama_get_tinymce_settings({ selector: '#unmarked_editor' }));
      JS
      wait_for_editor('unmarked_editor')
    end

    # The id of the text editor of the custom field on the open form.
    def custom_field_editor
      id = "(tinymce.editors.filter(function (editor) { return editor.id !== 'post_content'; })[0] || {}).id"
      wait_until { page.evaluate_script(id) }
      page.evaluate_script(id).tap { |found| wait_for_editor(found) }
    end

    def add_custom_field_editor(kind)
      site.post_types.find(post_type_id).add_custom_field_group({ name: 'Extra', slug: "paste-#{kind.downcase}" }, kind)
          .add_manual_field({ name: 'Body', slug: 'paste_body' }, { field_key: 'editor' })
    end

    # The paste filter is the same for each role. These pastes of an administrator have their examples
    # above.
    it 'takes the items out of each kind of pasted markup for a role without post_content_unfiltered_html' do
      open_editor_as_writer

      expect(paste(handlers)).to include('<div>div</div>', '<span>span</span>', '<a href="/x">link</a>')
      { '<p><a href="javascript:a()">link</a></p>' => '<a>link</a>',
        '<p><a onclick="a()" onclick="b()" title="t">link</a></p>' => '<a title="t">link</a>',
        '<p title="a" title="b">first</p>' => '<p title="a">first</p>',
        '<p>text<!-- note --></p>' => 'text</p>',
        '<video controls><source src="x.mp4" onerror="a()"></video>' => 'x.mp4',
        '<p data-mce-selected="1">selected</p>' => 'selected</p>' }.each do |markup, kept|
        expect(paste(markup)).to include(kept)
        expect(editor_content).not_to match(/ on\w+=|javascript:|<!--|data-mce-/)
      end
      hover_and_click_everything
      expect(handler_ran).to be_nil
    end

    it 'gives the keep button in a custom field of a post to a role with post_content_unfiltered_html' do
      add_custom_field_editor('Post')
      open_editor_as_writer('post_content_unfiltered_html')

      content = paste('<div onclick="a()">div</div>', choice: :keep, editor: custom_field_editor)

      expect(content).to include('<div onclick="a()">div</div>')
    end

    it 'gives no keep button in a custom field of a post to a role without post_content_unfiltered_html' do
      add_custom_field_editor('Post')
      open_editor_as_writer

      start_paste('<div onclick="a()">div</div>', editor: custom_field_editor)

      expect(dialog_choices).to eq(%w[remove cancel])
    end

    it 'gives the keep button in a custom field of a category to a role with the settings permission' do
      add_custom_field_editor('Category')
      category = site.post_types.find(post_type_id).categories.create!(name: 'Cat', slug: 'cat-paste')
      role.set_meta("_post_type_#{site.id}", { 'manage_categories' => [post_type_id] })
      role.set_meta("_manager_#{site.id}", { 'settings' => 1 })
      admin_sign_in(writer.username, '12345678')
      visit "#{cama_root_relative_path}/admin/post_type/#{post_type_id}/categories/#{category.id}/edit"

      content = paste('<div onclick="a()">div</div>', choice: :keep, editor: custom_field_editor)

      expect(content).to include('<div onclick="a()">div</div>')
    end

    # The paste filter and the paste plugin read a paste with parsers of their own. So the paste
    # listener gives them a start tag that TinyMCE keeps open, as the editor of that role reads it.
    it 'reads a "/" before the end of a pasted start tag as a browser does for a role that is not trusted' do
      open_editor_as_writer

      expect(paste('<div class="a" />pasted</div>')).to include('<div class="a">pasted</div>')
      expect(paste('<div class="b" onclick="x()" />pasted</div>')).to include('<div class="b">pasted</div>')
    end

    # The parsers of the paste filter and of the paste plugin read a pre element that holds a code element.
    # After the code element, they make one space of each group of white space. So the paste listener
    # gives them the texts of the editor in the place of that white space.
    it 'keeps the lines after a code element in a pasted pre element for a role that is not trusted' do
      open_editor_as_writer

      expect(paste("<pre>a\n<code>b</code>\n  c</pre>")).to include("<pre>a\n<code>b</code>\n  c</pre>")
      # A comment is an item, so the dialog box opens, and the default choice inserts the paste.
      expect(paste("<pre>a\n<code>b</code>\n  c</pre><!--note-->")).to include("<pre>a\n<code>b</code>\n  c</pre>")
    end

    # A browser ignores a line feed directly after the start tag. The line feed of the paste stood there after
    # the filter removed the comment.
    it 'keeps the line feed after a comment that the default choice removes from a pasted pre element' do
      open_editor_as

      expect(paste("<pre><!--c-->\nabc</pre>")).to include("<pre>\n\nabc</pre>")
    end

    # The parsers of the paste filter and of the paste plugin removed the space beside the element.
    it 'keeps the space beside a pasted script or style element for a role that is not trusted' do
      open_editor_as_writer

      start_paste('<p>a<script>x()</script> b</p>')
      expect(dialog_open?).to be(false)
      expect(editor_content).to include('<p>a b</p>')
      expect(paste('<p>a <style>s{}</style> b</p>')).to include('<p>a b</p>')
      expect(paste('<p>a<!--n--> <script>x()</script> b<div onclick="x()">c</div></p>')).to include('<p>a b</p>')
      expect(paste('a <noscript>n</noscript> b')).to include('a <noscript>n</noscript> b')
    end

    # The word at the other side of the white space is in the document then, and not in the paste.
    it 'keeps the space beside a script or style element at the start of a paste for a role that is not trusted' do
      open_editor_as_writer

      ['<script>x()</script> one', ' <style>s{}</style>one'].each do |markup|
        expect(paste(markup)).to eq('<p>written one</p>')
      end
    end

    it 'gives no keep button to a role without post_content_unfiltered_html' do
      open_editor_as_writer

      start_paste('<p>pasted</p><div onclick="window.top.camaPasteRan = 46">div</div>')

      expect(dialog_items).to eq(['<div onclick="window.top.camaPasteRan = 46">'])
      expect(dialog_choices).to eq(%w[remove cancel])
      choose(:remove)
      hover_and_click_everything
      expect(editor_content).to include('pasted', '<div>div</div>')
      expect(handler_ran).to be_nil
    end

    # The editor of a role with no keep button removes the onerror attribute of an img element, and
    # a script element outside media content. The dialog box has nothing to ask about.
    it 'does not open for a role with no keep button when the editor removes each item itself' do
      open_editor_as_writer

      start_paste('<p>pasted <img src="x.png" alt="" onerror="window.top.camaPasteRan = 41"></p>' \
                  '<script>window.top.camaPasteRan = 42;</script>')

      expect(dialog_open?).to be(false)
      expect(editor_content).to include('pasted', '<img src="x.png" alt="" />')
      expect(editor_content).not_to match(/onerror|script/)
      expect(handler_ran).to be_nil
    end

    # The filter also removes the white space beside such an element at the start or the end of a block. The
    # dialog box then opened, though the editor removes the script element itself.
    it 'does not open for a role with no keep button when the filter also removes white space' do
      open_editor_as_writer

      ['<p> <script>x()</script> pasted</p>', '<p>pasted <script>x()</script> </p>',
       '<script>x()</script> pasted', 'pasted <script>x()</script>'].each do |markup|
        start_paste(markup)

        expect(dialog_open?).to be(false)
        expect(editor_content).to include('pasted')
        expect(editor_content).not_to include('script')
      end
      # In a code element too, the editor inserts the same content with the script element and without it.
      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content');
        editor.setContent('<p><code>xy</code></p>');
        editor.selection.setCursorLocation(editor.getBody().querySelector('code').firstChild, 1);
        editor.execCommand('mceInsertClipboardContent', false, { content: ' <b id="i"></b><b> <script>x()</script> </b>' });
      JS
      expect(dialog_open?).to be(false)
      # Without the script element, this paste holds nothing. The default choice then keeps a selected text.
      start_paste(' <script>x()</script> ')

      expect(dialog_open?).to be(true)
    end

    # A paste with a block element goes into a pre element as lines, with or without the filter. So
    # the editor compares the lines.
    it 'does not open for a role with no keep button at a paste into a pre element with only an onerror attribute' do
      open_editor_as_writer

      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content');
        editor.setContent('<pre>ab</pre>');
        editor.focus();
        editor.selection.setCursorLocation(editor.getBody().firstChild.firstChild, 1);
        var clipboard = new DataTransfer();
        clipboard.setData('text/html', '<div>one <img src="x.png" alt="" onerror="window.top.camaPasteRan = 43"></div><div>two</div>');
        editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      JS

      expect(dialog_open?).to be(false)
      expect(editor_content).to eq("<pre>aone <img src=\"x.png\" alt=\"\" />\ntwob</pre>")
      expect(handler_ran).to be_nil
    end

    # One element can hold very many items. The filter gave all the items of an element to one
    # function call, which stopped with an error for about 125,000 items.
    # - The paste takes less than one second. On a busy machine, it took more than the 30 seconds that
    #   the driver gives a script.
    it 'removes 150,000 on* attributes of one element' do
      open_editor_as_writer
      timeouts = page.driver.browser.manage.timeouts
      script_timeout = timeouts.script
      timeouts.script = 110

      page.execute_script(<<~JS)
        var editor = tinymce.get('post_content'), attributes = [];
        for (var i = 0; i < 150000; i++) attributes.push('on' + i + '=1');
        editor.setContent('<p>written</p>');
        editor.focus();
        editor.selection.select(editor.getBody(), true);
        editor.selection.collapse(false);
        var clipboard = new DataTransfer();
        clipboard.setData('text/html', '<em ' + attributes.join(' ') + '>pasted</em>');
        editor.getBody().dispatchEvent(new ClipboardEvent('paste', { clipboardData: clipboard, bubbles: true, cancelable: true }));
      JS

      expect(dialog_open?).to be(false)
      expect(editor_content).to eq('<p>written<em>pasted</em></p>')
    ensure
      timeouts.script = script_timeout if script_timeout
    end

    # The editor of a trusted role keeps an attribute name with a special character of a media
    # element under a name that starts with data-cama-name-. The editor of another role cannot put
    # that name back, so the paste filter reads the name of the author from a pasted placeholder.
    it 'leaves no data-cama-name- name of a pasted media placeholder for a role with no keep button' do
      open_editor_as_writer

      content = paste('<p><img data-mce-object="video" data-mce-p-data-cama-name-zz9-40-70-6c-61-79="p" ' \
                      'data-mce-p-src="x.mp4" src="/favicon.ico" width="300" height="150" /></p>')

      expect(content).to include('<video src="x.mp4" width="300" height="150"')
      expect(content).not_to include('data-cama-name-')
    end

    # The editor of a trusted role keeps such an item, so the dialog box asks about it.
    it 'opens for an administrator when the paste holds an onerror attribute of an img element' do
      open_editor_as

      start_paste('<p>pasted <img src="/favicon.ico" alt="" onerror="a()"></p>')

      expect(dialog_items).to eq(['<img onerror="a()">'])
    end

    it 'gives the keep button to a role with post_content_unfiltered_html, only in a marked field' do
      open_editor_as_writer('post_content_unfiltered_html')
      add_editor_without_mark

      start_paste('<div onclick="a()">div</div>')

      expect(dialog_choices).to eq(%w[remove keep cancel])
      choose(:cancel)
      start_paste('<div onclick="a()">div</div>', editor: 'unmarked_editor')
      expect(dialog_choices).to eq(%w[remove cancel])
    end

    it 'gives the keep button to an administrator in a field that is not marked' do
      open_editor_as
      add_editor_without_mark

      content = paste('<div onclick="a()">div</div>', choice: :keep, editor: 'unmarked_editor')

      expect(content).to include('<div onclick="a()">div</div>')
    end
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
