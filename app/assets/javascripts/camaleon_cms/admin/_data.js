function cama_get_tinymce_settings(settings){
    if(!settings) settings = {};
    var def = {
        selector: ".tinymce_textarea",
        plugins: "advlist autolink lists link image charmap print preview hr anchor pagebreak searchreplace wordcount visualblocks visualchars code fullscreen insertdatetime media nonbreaking save table contextmenu directionality emoticons template paste textcolor colorpicker textpattern filemanager",
        menubar: "edit insert view format table tools",
        image_advtab: true,
        statusbar: true,
        paste: true,
        toolbar_items_size: 'small',
        content_css: tinymce_global_settings["custom_css"].join(","),
        convert_urls: false,
        // The HTML filter of the media plugin removes script, noscript and svg elements and on*
        // attributes from the content of video, audio, iframe and object elements, and writes their
        // style attributes again. It does this in the browser before the save, so the stored content
        // is not what the author wrote. Camaleon refuses unsafe content at the save and never changes
        // it (the remedy rule in docs/security/permissions.md). The document of the editor shows a
        // placeholder for a media element and runs no script of its content, with or without the
        // filter. Without the filter, the Preview command runs these scripts in a frame with
        // sandbox="allow-scripts". On Internet Explorer and the legacy Edge, that frame has no
        // sandbox. A media element inside an element with a data-ephox-embed-iri attribute gets no
        // placeholder and no filter.
        media_filter_html: false,
        //forced_root_block: '',
        extended_valid_elements: 'i[*],div[*],p[*],li[*],a[*],ol[*],ul[*],span[*]',
        toolbar: "bold italic | alignleft aligncenter alignright alignjustify | fontselect fontsizeselect | bullist numlist | outdent indent | undo redo | link unlink image media | forecolor backcolor | styleselect template "+tinymce_global_settings["custom_toolbar"].join(","),
        image_caption: true,
        language: CURRENT_LOCALE,
        relative_urls: false,
        remove_script_host: false,
        browser_spellcheck : true,
        language_url: tinymce_global_settings["language_url"],
        file_browser_callback: function(field_name, url, type, win) {
            $.fn.upload_filemanager({
                formats: type,
                selected: function(file, response){
                    $('#' + field_name).val(file.url);
                }
            });
        },
        fix_list_elements: true,
        setup: function (editor) {
            editor.on('blur', function () {
                tinymce.triggerSave();
                $('textarea#'+editor.id).trigger('change');
            });
            
            // The editor writes an empty paragraph with no attributes as a line break.
            // - The text of a script or a comment can contain "<p></p>". That text must not change.
            //   For this reason, the paragraphs are marked as elements, not found in the output text.
            // - The serializer of the editor parses the content, its filters change the parsed
            //   elements, and then it writes them. The filters for different element names run in
            //   the sequence in which the content names them first. Thus other filters can empty a
            //   paragraph after this filter, for example the filter that removes the last "br" of a
            //   block, or the filter that removes bookmarks.
            // - For this reason, this filter only gives each paragraph an attribute with a random
            //   value. The value is the same for all the content of one editor. No other filter
            //   reads this attribute, so the other filters change the same elements as before. A
            //   paragraph that has this attribute in the content keeps it and gets no mark.
            // - PostProcess gets the output text. A paragraph that has only this attribute and no
            //   content becomes a line break. Then the attribute is removed from all paragraphs.
            // - Without PostProcess (no_events, or a tree), the filter does nothing.
            var paragraph_mark = Math.random().toString(36).slice(2);
            var paragraph_mark_text = ' data-cama-paragraph="' + paragraph_mark + '"';
            editor.on('PreInit', function () {
                editor.serializer.addNodeFilter('p', function (nodes, name, args) {
                    if (args.no_events || args.format === 'tree') return;
                    for (var i = 0; i < nodes.length; i++) {
                        if (!('data-cama-paragraph' in nodes[i].attributes.map)) nodes[i].attr('data-cama-paragraph', paragraph_mark);
                    }
                });
            });
            editor.on('PostProcess', function (e) {
                e.content = e.content.split('<p' + paragraph_mark_text + '></p>').join('<br />').split(paragraph_mark_text).join('');
            });

            // An element can have two attributes with one name. The HTML parser keeps the first one, so
            // a page shows the first one and the save scan reads only the first one. TinyMCE reads a
            // style, href or src value from a list by name, which holds the last one, and stores it at
            // a save. So this filter keeps only the first attribute of each name.
            // - A node filter runs before the attribute filter of TinyMCE that reads these values.
            // - A node filter needs the name of each element, so it gets each name of the schema. A
            //   schema can admit an element by a pattern, such as "*[*]", and then does not hold its
            //   name. So the parse function of the editor gives the filter to each tag name of the
            //   markup before the parse.
            // - Another node filter can read these values and write them again. The media plugin has such
            //   a filter, and TinyMCE has one for a strike element. So this filter is the first node
            //   filter of each name.
            // - TinyMCE parses markup that insertContent puts at the caret two times when that markup is
            //   not valid there. An example is a paragraph in a paragraph. TinyMCE marks the first parse
            //   as invalid, runs no filter on it, and writes it with the last attribute of each name.
            //   The filters of the second parse thus get one attribute. So the parse function of the
            //   editor removes the later attributes of a parse that TinyMCE marks as invalid.
            // - The paste plugin parses a paste with a parser of its own, and writes the last attribute
            //   of each name. So the paste filter below removes the later attributes too.
            var keepFirstAttributes = function (node) {
                var attrs = node.attributes, seen = Object.create(null), kept = 0;
                if (!attrs) return;
                // One pass moves the kept attributes to the front of the list. A splice for each later
                // attribute took very long for a tag with many copies of one attribute.
                for (var j = 0; j < attrs.length; j++) {
                    if (seen[attrs[j].name]) continue;
                    seen[attrs[j].name] = true;
                    attrs.map[attrs[j].name] = attrs[j].value;
                    attrs[kept++] = attrs[j];
                }
                attrs.length = kept;
            };
            editor.on('PreInit', function () {
                var parser = editor.parser, parse = parser.parse;
                var filtered = Object.create(null), added = null, tagStart = /<([A-Za-z][A-Za-z0-9\-_:.]*)/g;
                var keepFirstOfEach = function (nodes) {
                    for (var i = 0; i < nodes.length; i++) keepFirstAttributes(nodes[i]);
                };
                // Gives the filter to a name one time. TinyMCE raises an error when a name that each
                // object has, such as "constructor", gets a filter.
                var filterName = function (name) {
                    if (filtered[name] || name in Object.prototype) return;
                    filtered[name] = true;
                    parser.addNodeFilter(name, keepFirstOfEach);
                    added = added || Object.create(null);
                    added[name] = true;
                };
                // Puts the filter first in the list of each name that got it after the last call.
                // - One read of the lists serves all these names. A read for each name took very long
                //   for markup with many tag names.
                // - An old TinyMCE 4, such as 4.7.4, cannot give the lists. The filter then runs after
                //   the node filters that TinyMCE added before it.
                var putFiltersFirst = function () {
                    var names = added;
                    added = null;
                    if (!names || !parser.getNodeFilters) return;
                    tinymce.each(parser.getNodeFilters(), function (list) {
                        if (names[list.name]) list.callbacks.unshift(list.callbacks.pop());
                    });
                };
                // TinyMCE finds a node filter by the name of the node. A rule of the schema can give an
                // element another name, and code can add such a rule at any time. So each tag gives the
                // filter to its name, and to the name that its rule gives at that time.
                var filterTag = function (name) {
                    var rule = editor.schema.getElementRule(name);
                    filterName(name);
                    if (rule && rule.outputName) filterName(rule.outputName);
                };
                for (var name in editor.schema.elements) filterTag(name);
                putFiltersFirst();
                parser.parse = function (html, args) {
                    var tag;
                    // sameReferences is below. TinyMCE then reads each character reference as a browser.
                    html = sameReferences(html);
                    tagStart.lastIndex = 0;
                    while ((tag = tagStart.exec(html))) filterTag(tag[1].toLowerCase());
                    putFiltersFirst();
                    var root = parse.call(this, html, args);
                    if (args && args.invalid) {
                        for (var node = root; node; node = node.walk()) keepFirstAttributes(node);
                    }
                    return root;
                };
            });

            // By default, TinyMCE removes an href or src value that it reads as a script URL. It removes
            // the value before a node filter gets the attributes, so a later attribute of that name took
            // the place of the first one. So this setup turns that filter off, and the editor removes no
            // URL value. The save scan refuses a script URL of a role that it does not trust.
            // - The settings of the page win: allow_script_urls: false gives the URL filter of TinyMCE.
            // - This setup sets the value, and the default settings do not hold it. An editor of a page
            //   with its own setup has no first-attribute filter. The URL filter of TinyMCE is then its
            //   guard against a later script URL, which the save scan does not read.
            // - An iframe with a javascript: src then runs its script in the editor, as on a page
            //   (intended).
            // - The paste plugin parses a paste with a parser of its own, which keeps the URL filter.
            // - TinyMCE reads some character references in another way than the HTML parser, such as
            //   "&#106q;", which it reads as "j". sameReferences below writes such a reference again.
            //   TinyMCE also removes each U+FEFF at a save. The save scan refuses both in an
            //   attribute value of a role that it does not trust.
            if (!('allow_script_urls' in editor.settings)) editor.settings.allow_script_urls = true;

            // The paste plugin gives a paste with a mark of Word to its Word filter before the paste
            // filter below gets it. That Word filter writes the last of two attributes with one name.
            // So keepFirstInMarkup removes the later attributes of pasted markup before the paste
            // plugin reads it.
            // - The paste plugin removes some markup of Word with expressions on the text of the paste.
            //   So keepFirstInMarkup changes only the text of a tag that has two attributes with one
            //   name, and writes no other markup again.
            // - keepFirstInMarkup reads the markup with the two expressions of the parser of TinyMCE.
            //   As that parser, it adds a ">" after the markup, and reads the content of a raw text
            //   element, such as style, as text. Without that ">", the first expression takes very
            //   long for a tag that the markup leaves open.
            // - keepFirstInMarkup keeps its change only when the parser of TinyMCE reads the same
            //   markup in the changed text, without the later attributes.
            // - The paste plugin changes the text of a paste after keepFirstInMarkup read it, for example
            //   when its Word filter removes an img tag. A tag with two attributes with one name that
            //   the plugin makes in this way keeps the last one (intended).
            // - At a paste event, the paste plugin reads the clipboard of the event that each listener
            //   gets. The listener below runs first, and gives the plugin a clipboard with the new
            //   markup.
            // - The paste command and a drop call the pasteHtml function of the paste plugin.
            var markupToken = /<(?:!--[\s\S]*?--!?>|!\[CDATA\[[\s\S]*?\]\]>|!DOCTYPE[\s\S]*?>|\?[^\s\/<>]+ ?[\s\S]*?[?\/]>|\/[A-Za-z][A-Za-z0-9\-_:.]*>|([A-Za-z][A-Za-z0-9\-_:.]*)((?:\s+[^"'>]+(?:"[^"]*"|'[^']*'|[^>]*))*|\/|\s+)>)/g;
            var attributeOfTag = /([\w:\-]+)(?:\s*=\s*(?:"[^"]*"|'[^']*'|[^>\s]+))?/g;
            // What the parser of TinyMCE reads in the markup, with only the first attribute of each name
            // when firstOnly is true.
            var parserEvents = function (markup, firstOnly) {
                var events = [];
                new tinymce.html.SaxParser({
                    validate: false, allow_script_urls: true, allow_conditional_comments: true,
                    comment: function (text) { events.push('comment', text); },
                    cdata: function (text) { events.push('cdata', text); },
                    text: function (text) { events.push('text', text); },
                    pi: function (name, text) { events.push('pi', name, text); },
                    doctype: function (text) { events.push('doctype', text); },
                    end: function (name) { events.push('end', name); },
                    start: function (name, attrs, empty) {
                        var seen = Object.create(null);
                        events.push('start', name, empty ? '1' : '0');
                        for (var i = 0; i < attrs.length; i++) {
                            if (firstOnly && seen[attrs[i].name]) continue;
                            seen[attrs[i].name] = true;
                            events.push(attrs[i].name, attrs[i].value);
                        }
                    }
                }, new tinymce.html.Schema(editor.settings)).parse(markup);
                return events.join('\u0000');
            };
            // True when the attributes of a tag hold the mark of an empty element. For the parser of
            // TinyMCE, the first "/" of the attributes is then their last character.
            var emptyMark = function (attributes) { return attributes.indexOf('/') === attributes.length - 1; };
            var keepFirstInMarkup = function (markup) {
                if (!markup) return markup;
                markup = String(markup);
                try {
                    var rawText = new tinymce.html.Schema(editor.settings).getSpecialElements();
                    var source = markup + '>';
                    // The markup without the later attributes. The number of the try says what a later
                    // attribute leaves in its place.
                    var withoutLater = function (attempt) {
                        var edited = '', index = 0, match;
                        markupToken.lastIndex = 0;
                        while ((match = markupToken.exec(source))) {
                            var name = match[1], tag = match[0], end = match.index + tag.length;
                            // As the parser: a token that needs the added ">" is text.
                            if (end > markup.length) break;
                            if (name && match[2]) {
                                var seen = Object.create(null);
                                // In the first two tries, two spaces take the place of a later attribute. With one
                                // space or none, the parser can end the tag in a value in quotes, or join two
                                // values. When an "=" follows the later attribute, a comma takes its place. With
                                // white space only, the parser gives that "=" to an attribute with no value
                                // before it.
                                var attributes = match[2].replace(attributeOfTag, function (pair, attributeName, offset, whole) {
                                    var key = attributeName.toLowerCase();
                                    if (!seen[key]) { seen[key] = true; return pair; }
                                    if (attempt === 3) return pair.replace(/[^\s"'>\/]/g, ',');
                                    var filler = /^\s*=/.test(whole.slice(offset + pair.length)) ? ' , ' : '  ';
                                    return attempt === 2 ? filler + pair.replace(/[^"']/g, '') : filler;
                                });
                                // A later attribute can hold the "/" that marks an empty element. The changed
                                // tag then gets that mark back. A later attribute can also hold the first "/"
                                // of a tag that is no empty element. A space after the last "/" then keeps
                                // the changed tag open.
                                if (emptyMark(match[2]) && !emptyMark(attributes)) attributes += '/';
                                else if (!emptyMark(match[2]) && emptyMark(attributes)) attributes += ' ';
                                tag = '<' + name + attributes + '>';
                            }
                            var endTag = name && rawText[name.toLowerCase()];
                            if (endTag instanceof RegExp) {
                                endTag.lastIndex = end;
                                var closed = endTag.exec(markup);
                                var contentEnd = closed ? closed.index + closed[0].length : markup.length;
                                tag += markup.slice(end, contentEnd);
                                end = markupToken.lastIndex = contentEnd;
                            }
                            edited += markup.slice(index, match.index) + tag;
                            index = end;
                        }
                        return edited + markup.slice(index);
                    };
                    var edited = withoutLater(1);
                    if (edited === markup) return markup;
                    var events = parserEvents(markup, true);
                    // The parser finds the end of a tag from its white space, its quotes and its ">"
                    // characters. Without a later attribute, a tag can thus end at another place.
                    // - The second try leaves the quote characters of each later attribute in its place.
                    // - The third try keeps the white space, the quotes, each ">" and each "/" of a later
                    //   attribute. A comma takes the place of each other character.
                    for (var attempt = 1; attempt <= 3; attempt++) {
                        if (attempt > 1) edited = withoutLater(attempt);
                        if (events === parserEvents(edited, false)) return edited;
                    }
                    return markup;
                } catch (error) {
                    // The parser of TinyMCE raises an error for some markup, such as a tag with the name
                    // "constructor". The paste plugin then gets the paste as it was.
                    return markup;
                }
            };
            editor.on('paste', function (e) {
                var data = e.clipboardData;
                if (!editor.plugins.paste || !data || !data.getData) return;
                e.clipboardData = {
                    types: data.types, items: data.items, files: data.files,
                    getData: function (type) {
                        var value = data.getData(type);
                        return /^text\/html$/i.test(type) ? keepFirstInMarkup(value) : value;
                    }
                };
            }, true);
            editor.on('PreInit', function () {
                var clipboard = editor.plugins.paste && editor.plugins.paste.clipboard;
                if (!clipboard) return;
                var pasteHtml = clipboard.pasteHtml;
                clipboard.pasteHtml = function (html, internal) {
                    return pasteHtml.call(this, keepFirstInMarkup(html), internal);
                };
            });

            // TinyMCE reads some character references in another way than a browser.
            // - It reads a name with no ";", such as "&amp" before a space, as text.
            // - It reads all letters and digits after "&#" as one number, so "&#8217s" loses its "s".
            // - It reads "&ltp;" in an attribute value as "<p;".
            // So a save stored another value than the one that the page showed. The parse function of
            // the editor thus gives its markup to sameReferences first. sameReferences writes such a
            // reference again in a form that TinyMCE and a browser read in the same way.
            // - An inert document reads each attribute value and each text between two tags, as a
            //   browser reads it. That document runs no script and loads no file.
            // - sameReferences changes only an attribute value or a text that TinyMCE reads in another
            //   way. It writes no other markup again.
            // - It keeps its change only when the parser of TinyMCE reads the same tags and the same
            //   attribute names in the changed markup.
            // - TinyMCE reads no reference in the content of a raw text element, which is also a video
            //   element in the editor. sameReferences does not change that content.
            // - An editor of a page with its own setup reads a reference as TinyMCE does. So the save
            //   scan still refuses the references that make a script URL or a tag in that way.
            var inertDocument = document.implementation.createHTMLDocument('');
            var valueReader = inertDocument.createElement('div'), textReader = inertDocument.createElement('textarea');
            var referenceToken = new RegExp(markupToken.source, 'g');
            // As the parser of TinyMCE reads the attributes of a tag. A name can have no value.
            var valueOfTag = /([\w:\-]+)(?:(\s*=\s*)("[^"]*"|'[^']*'|[^>\s]+))?/g;
            // Finds a "&" that starts none of these five references. TinyMCE and a browser read each
            // of the five in the same way, so a text with no other "&" needs no check.
            var otherReference = /&(?!(?:amp|lt|gt|quot|nbsp);)/;
            var lineEnd = /\r\n?/g, nul = String.fromCharCode(0), noBreakSpace = String.fromCharCode(160);
            // The value in a form that TinyMCE and a browser read in the same way. The form has no
            // quote and no "/", so it changes no other part of a tag.
            var writtenAgain = function (value) {
                return value.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
                    .replace(/"/g, '&quot;').replace(/'/g, '&#39;').replace(/\//g, '&#47;')
                    .split(noBreakSpace).join('&nbsp;');
            };
            // True when TinyMCE reads the text as the browser read it. TinyMCE writes each line end to
            // the document of the editor as a character, and that document reads it as a line feed.
            // So both readings get that form first. A carriage return that "&#13;" gives is thus no
            // difference. A save stores that carriage return as a line feed in an attribute value and
            // in a pre element (a limit of TinyMCE).
            var lineFeeds = function (text) { return text.replace(lineEnd, '\n'); };
            var sameReading = function (read, text) {
                return lineFeeds(read) === lineFeeds(tinymce.html.Entities.decode(text));
            };
            // The names and the tags that the parser of TinyMCE reads, without the values and the text.
            var parserShape = function (markup) {
                var shape = [];
                new tinymce.html.SaxParser({
                    validate: false, allow_script_urls: true, allow_conditional_comments: true,
                    comment: function (text) { shape.push('comment', text); },
                    cdata: function (text) { shape.push('cdata', text); },
                    text: function (text, raw) { shape.push(raw ? 'raw' + text : 'text'); },
                    pi: function (name, text) { shape.push('pi', name, text); },
                    doctype: function (text) { shape.push('doctype', text); },
                    end: function (name) { shape.push('end', name); },
                    start: function (name, attrs, empty) {
                        shape.push('start', name, empty ? '1' : '0');
                        for (var i = 0; i < attrs.length; i++) shape.push(attrs[i].name);
                    }
                }, editor.schema).parse(markup);
                return shape.join(nul);
            };
            var sameReferences = function (markup) {
                if (typeof markup !== 'string' || markup.indexOf('&') < 0) return markup;
                try {
                    var rawText = editor.schema.getSpecialElements();
                    var values = Object.create(null), texts = Object.create(null);
                    // An attribute value that TinyMCE reads in another way gets double quotes and the
                    // value that a browser reads.
                    var sameValue = function (pair, attributeName, equals, source) {
                        if (!source || !otherReference.test(source)) return pair;
                        if (!(source in values)) {
                            var quote = source.charAt(0);
                            var quoted = source.length > 1 && (quote === '"' || quote === "'") && source.slice(-1) === quote;
                            valueReader.innerHTML = '<i a=' + source + '>';
                            var element = valueReader.firstChild, read = null;
                            if (element && valueReader.childNodes.length === 1 && element.nodeName === 'I' &&
                                element.attributes.length === 1 && element.attributes[0].name === 'a') {
                                read = element.getAttribute('a');
                            }
                            values[source] = read === null || sameReading(read, quoted ? source.slice(1, -1) : source) ?
                                source : '"' + writtenAgain(read) + '"';
                        }
                        return attributeName + equals + values[source];
                    };
                    // A text that TinyMCE reads in another way becomes the text that a browser reads.
                    // - TinyMCE reads each "<" of such a text as a character, so the textarea gets it
                    //   as a reference and reads no tag.
                    // - A browser reads "&#0;" as U+FFFD. TinyMCE reads U+0000, which the document of
                    //   the editor drops in the text of a paragraph. So such a text gets U+FFFD.
                    // - A text can also hold the character U+0000 itself. What a browser reads there
                    //   depends on the element, and a textarea reads U+FFFD. So that character stays
                    //   as written, and the textarea reads each part between two of them alone. No
                    //   reference has that character in it.
                    var samePart = function (part) {
                        if (!otherReference.test(part)) return part;
                        textReader.innerHTML = part.replace(/</g, '&lt;');
                        var read = textReader.textContent;
                        return sameReading(read, part) ? part : writtenAgain(read);
                    };
                    var sameText = function (text) {
                        if (!otherReference.test(text)) return text;
                        if (!(text in texts)) {
                            var parts = text.split(nul);
                            for (var i = 0; i < parts.length; i++) parts[i] = samePart(parts[i]);
                            texts[text] = parts.join(nul);
                        }
                        return texts[text];
                    };
                    var source = markup + '>', edited = '', index = 0, rest = markup.length, match;
                    referenceToken.lastIndex = 0;
                    while ((match = referenceToken.exec(source))) {
                        var name = match[1], tag = match[0], end = match.index + tag.length;
                        // A token that needs the added ">" is the last one. The parser reads such a
                        // start tag as text, and each other such token as that token. The markup
                        // from that token on stays as written.
                        if (end > markup.length) { rest = match.index; break; }
                        if (name && match[2] && match[2].indexOf('&') >= 0) {
                            var attributes = match[2].replace(valueOfTag, sameValue);
                            // A value with no quotes can hold the "/" that marks an empty element for
                            // TinyMCE. The changed tag then gets that mark back. A changed value can
                            // also lose the first "/" of a tag that is no empty element. A space after
                            // the last "/" then keeps the changed tag open.
                            if (emptyMark(match[2]) && !emptyMark(attributes)) attributes += '/';
                            else if (!emptyMark(match[2]) && emptyMark(attributes)) attributes += ' ';
                            tag = '<' + name + attributes + '>';
                        }
                        edited += sameText(markup.slice(index, match.index)) + tag;
                        var endTag = name && rawText[name.toLowerCase()];
                        if (endTag instanceof RegExp) {
                            endTag.lastIndex = end;
                            var closed = endTag.exec(markup);
                            var contentEnd = closed ? closed.index + closed[0].length : markup.length;
                            edited += markup.slice(end, contentEnd);
                            end = referenceToken.lastIndex = contentEnd;
                        }
                        index = end;
                    }
                    edited += sameText(markup.slice(index, rest)) + markup.slice(rest);
                    return edited !== markup && parserShape(edited) === parserShape(markup) ? edited : markup;
                } catch (error) {
                    // The parser of TinyMCE raises an error for some markup, such as a tag with the name
                    // "constructor". TinyMCE then gets the markup as it was.
                    return markup;
                }
            };

            // The save scan lets some roles store markup that can run. The page says so with a
            // data-cama-paste-keep attribute around the field, and the admin layout says so for
            // an administrator (docs/security/permissions.md).
            var trusted = (window.tinymce_global_settings && tinymce_global_settings.paste_keep === true) ||
                $(editor.getElement()).closest('[data-cama-paste-keep="true"]').length > 0;

            // The markup of a paste as the paste event gives it. This listener runs first, before
            // the paste filters of TinyMCE, of the page and of a plugin. In Chrome, a filter of the
            // paste plugin removes each style attribute of a paste from another page. The keep
            // choice of the dialog inserts this markup.
            var pasteAsGiven = null;
            editor.on('PastePreProcess', function (e) { pasteAsGiven = e.content; }, true);

            // A paste brings markup from another page. The author did not write it and does not see it.
            // A pasted on* attribute ran in the document of the editor, which has the origin of the
            // admin page, and an admin save stored it. So a paste loses what can run a script. The
            // text-editor-paste-filter spec of OpenSpec lists the rules. Content that the author
            // writes does not change (the remedy rule in docs/security/permissions.md).
            // - The listener is added at PreInit, after the plugins add theirs. The filters of the paste
            //   plugin and the paste_preprocess setting of the page thus run first.
            // - The markup is parsed with a new schema and no validation. The schema of the editor reads
            //   the content of video, audio and object as raw text, and a browser reads it as markup.
            // - In media content, a paste keeps a link, a plaintext and a style element (intended).
            // - With a PastePostProcess listener of a page, an old browser writes "<" in an attribute
            //   value as it is. The filter does not guard against that (intended).
            // - Before the filter removes an item that can run code or hide markup, a dialog shows
            //   each such item as text. The author pastes without the items, or cancels. A trusted
            //   role can also keep the paste as it came, with no paste filter (intended).
            editor.on('PreInit', function () {
                // Filters the markup of a paste. The result holds the new markup, or null when the
                // filter changed nothing. It also holds the text of each removed item that can run
                // code or hide markup, for the dialog.
                var filterPaste = function (content) {
                    var schema = new tinymce.html.Schema(editor.settings);
                    // The elements whose content is raw text for the editor and markup for a browser.
                    var special = schema.getSpecialElements(), editorSpecial = editor.schema.getSpecialElements();
                    var rawInEditor = [];
                    for (var tag in editorSpecial) if (!special[tag]) rawInEditor.push(tag);
                    // allow_script_urls: the parser keeps a script URL, so that the walk sees it and
                    // the markup is written again. Else the parser drops it, and the paste stays as it was.
                    var parser = new tinymce.html.DomParser({ validate: false, allow_script_urls: true }, schema);
                    var serializer = new tinymce.html.Serializer({ validate: false }, schema);
                    var parse = function (markup) { return parser.parse(markup, { forced_root_block: false, isRootContent: true }); };
                    var root = parse(content);
                    var urlAttribute = /^(src|href|data|background|formaction|poster|xlink:href|action)$/i;
                    // An SVG set or animate element puts the value of these attributes into another
                    // attribute, such as href.
                    var animationAttribute = /^(to|from|by|values)$/i;
                    // The parser can skip an element whose first attribute is data-mce-bogus="all", with
                    // its content, and the walk then does not see that content. The parser of the editor
                    // does not always skip the same element. So a paste with the text data-mce-bogus, in
                    // any form, is always written again.
                    var removed = [], unwrapped = [], changed = /data-mce-bogus/i.test(content);
                    // found: the removed items for the dialog. Each one has the node from which the
                    // search for a removed element around it starts.
                    var found = [];
                    var remove = function (node, text, helperElement) {
                        if (node.camaRemoved) return;
                        node.camaRemoved = true;
                        removed.push(node);
                        found.push({ within: node.parent, text: text, helper: helperElement && node });
                    };
                    var scriptUrl = function (value) {
                        // As the parser of the editor reads a URL.
                        var url = String(value).replace(/[\s\x00-\x1F]+/g, '');
                        try { url = decodeURIComponent(url); } catch (ex) { url = unescape(url); }
                        return /((java|vb)script|mhtml):/i.test(url);
                    };
                    // A use element copies the elements of its target into the page, with their on*
                    // attributes. The target can be in the document of a data: URL.
                    var dataUrl = function (value) {
                        return /(^|;)data:/i.test(String(value).replace(/[\s\x00-\x1F]+/g, ''));
                    };
                    var metaRefresh = function (node) {
                        if (node.name !== 'meta' || !node.attributes) return false;
                        // Each copy: a browser uses the first of two http-equiv attributes.
                        for (var k = 0; k < node.attributes.length; k++) {
                            if (node.attributes[k].name === 'http-equiv' && /refresh/i.test(node.attributes[k].value)) return true;
                        }
                        return false;
                    };
                    // A helper element of an editor has a data-mce-bogus attribute with a value.
                    // Each copy: the value "all" in one copy is sufficient.
                    var helper = function (node) {
                        var marked = false;
                        for (var k = 0; k < node.attributes.length; k++) {
                            if (node.attributes[k].name !== 'data-mce-bogus' || !node.attributes[k].value) continue;
                            if (node.attributes[k].value === 'all') return 'all';
                            marked = true;
                        }
                        return marked;
                    };
                    var rawText = function (node) {
                        var text = '';
                        for (var child = node.firstChild; child; child = child.next) text += child.value || '';
                        return text;
                    };
                    // The start tag of an element, for the dialog. Each value is the value that a
                    // browser reads, with its character references decoded. The walk keeps the start tag
                    // of an element before it removes an attribute, so that a removed element shows it.
                    var startTag = function (node) {
                        if (node.camaStartTag) return node.camaStartTag;
                        var text = '<' + node.name;
                        for (var k = 0; k < node.attributes.length; k++) text += ' ' + node.attributes[k].name + '="' + node.attributes[k].value + '"';
                        return text + '>';
                    };
                    // A placeholder of the media plugin holds most attributes of its media element in
                    // data-mce-p- attributes, and the content in data-mce-html. The markup of the
                    // element is parsed again, so the walk below reads all of it. The media element
                    // gets the first of two attributes with one name of its placeholder.
                    var placeholders = [];
                    // The first data-mce-object says if the element is a placeholder, and of what.
                    var firstObject = function (node) {
                        for (var k = 0; node.attributes && k < node.attributes.length; k++) {
                            if (node.attributes[k].name === 'data-mce-object') return node.attributes[k].value;
                        }
                    };
                    for (var placed = root.firstChild; placed; placed = placed.walk()) {
                        if (placed.type === 1 && /^(video|audio|object|embed|iframe)$/.test(firstObject(placed))) placeholders.push(placed);
                    }
                    for (var p = 0; p < placeholders.length; p++) {
                        var placeholder = placeholders[p];
                        keepFirstAttributes(placeholder);
                        var mediaName = placeholder.attr('data-mce-object');
                        var media = new tinymce.html.Node(mediaName, 1), endTag = '</' + mediaName + '>';
                        // The placeholder of an iframe is a span around a preview, which has the size.
                        var sized = /mce-preview-object/.test(placeholder.attr('class')) ? placeholder.firstChild : placeholder;
                        if (sized) keepFirstAttributes(sized);
                        if (mediaName !== 'audio' && sized) media.attr({ width: sized.attr('width'), height: sized.attr('height') });
                        media.attr('style', placeholder.attr('style'));
                        for (var a = 0; a < placeholder.attributes.length; a++) {
                            var stored = placeholder.attributes[a];
                            if (stored.name.indexOf('data-mce-p-') === 0 && stored.name.length > 11) media.attr(stored.name.substr(11), stored.value);
                        }
                        var markup = serializer.serialize(media);
                        if (placeholder.attr('data-mce-html') && mediaName !== 'embed') {
                            markup = markup.slice(0, -endTag.length) + unescape(placeholder.attr('data-mce-html')) + endTag;
                        }
                        var rebuilt = parse(markup);
                        while (rebuilt.firstChild) placeholder.parent.insert(rebuilt.firstChild, placeholder, true);
                        placeholder.remove();
                        changed = true;
                    }
                    for (var node = root.firstChild; node; node = node.walk()) {
                        var marked = node.type === 1 && node.attributes && helper(node);
                        if (node.type === 4) {
                            remove(node, '<![CDATA[' + node.value + ']]>');
                        } else if (node.type === 7) {
                            remove(node, '<?' + node.name + (node.value ? ' ' + node.value : '') + '?>');
                        } else if (node.type === 8) {
                            remove(node, '<!--' + node.value + '-->');
                        } else if (node.name === 'script') {
                            remove(node, startTag(node) + rawText(node) + '</script>');
                        } else if (node.name === 'base' || metaRefresh(node)) {
                            remove(node, startTag(node));
                        } else if (node.type === 3 && node.parent.name !== 'script' &&
                                   special[node.parent.name] && node.value.indexOf('<') >= 0) {
                            // The serializer writes raw text as it is.
                            remove(node.parent, startTag(node.parent) + rawText(node.parent) + '</' + node.parent.name + '>');
                        } else if (marked === 'all' ||
                                   (marked && (special[node.name] || rawInEditor.indexOf(node.name) >= 0))) {
                            // As the parser of the editor: it removes this helper element with its
                            // content. An unwrap would write the raw text as markup.
                            remove(node, serializer.serialize(node), true);
                        } else if (marked) {
                            // As the parser of the editor: it keeps only the content.
                            unwrapped.push(node);
                        } else if (node.type === 1 && node.attributes) {
                            if (rawInEditor.indexOf(node.name) >= 0) changed = true;
                            // A browser uses the first of two attributes with one name. The filter removes
                            // the later ones first, so a later one cannot take the place of an unsafe one.
                            var count = node.attributes.length;
                            keepFirstAttributes(node);
                            if (node.attributes.length !== count) changed = true;
                            node.camaStartTag = startTag(node);
                            // The loop goes from the last attribute to the first, and the dialog
                            // lists the items of an element in the sequence of its attributes.
                            var ofNode = [];
                            for (var i = node.attributes.length - 1; i >= 0; i--) {
                                var name = node.attributes[i].name, value = node.attributes[i].value;
                                var useTarget = node.name === 'use' && /^(xlink:)?href$/i.test(name);
                                // An attribute of an editor. The editor writes some of them back
                                // under another name, such as data-mce-href as href.
                                var ofEditor = /^data-mce-/i.test(name);
                                var canRun = /^(on|srcdoc$)/i.test(name) ||
                                    ((ofEditor || urlAttribute.test(name) || animationAttribute.test(name)) && scriptUrl(value)) ||
                                    ((useTarget || animationAttribute.test(name)) && dataUrl(value));
                                if (!canRun && !ofEditor) continue;
                                node.attributes.splice(i, 1);
                                delete node.attributes.map[name];
                                changed = true;
                                if (canRun) ofNode.unshift({ within: node, text: '<' + node.name + ' ' + name + '="' + value + '">' });
                            }
                            found.push.apply(found, ofNode);
                        }
                    }
                    // The text of a removed element shows the items inside it. A helper element of
                    // an editor is an item only when it holds an item.
                    var items = [];
                    for (var s = 0; s < found.length; s++) {
                        for (var around = found[s].within; around; around = around.parent) {
                            if (around.camaRemoved) around.camaHoldsItem = found[s].inside = true;
                        }
                    }
                    for (var t = 0; t < found.length; t++) {
                        if (!found[t].inside && (!found[t].helper || found[t].helper.camaHoldsItem)) items.push(found[t].text);
                    }
                    if (!changed && removed.length === 0 && unwrapped.length === 0) return { content: null, items: items };
                    // Collect first: remove() unlinks a node, and a walk from an unlinked node stops.
                    for (var u = 0; u < unwrapped.length; u++) unwrapped[u].unwrap();
                    for (var j = 0; j < removed.length; j++) removed[j].remove();
                    return { content: serializer.serialize(root), items: items };
                };

                // The markup as the editor reads it at the insert. The paste plugin parses a paste
                // with the schema of the editor and removes each meta element.
                var asTheEditorReads = function (markup) {
                    var parser = new tinymce.html.DomParser({}, editor.schema);
                    parser.addNodeFilter('meta', function (nodes) { for (var i = 0; i < nodes.length; i++) nodes[i].remove(); });
                    return new tinymce.html.Serializer({ validate: editor.settings.validate }, editor.schema)
                        .serialize(parser.parse(markup, { forced_root_block: false, isRootContent: true }));
                };

                var label = function (key, english) { return typeof I18n === 'function' ? I18n('paste.' + key, english) : english; };
                var asking = false, chosen = null;

                // Pastes the filtered markup with the paste command, at the place of the first
                // paste. The listener below gives the markup to the second event of that command.
                // The paste plugin and each later paste listener then read it as any paste.
                var pasteChosen = function (markup, internal, range) {
                    editor.focus();
                    editor.selection.setRng(range);
                    chosen = markup;
                    try {
                        editor.execCommand('mceInsertClipboardContent', false, { content: markup, internal: internal });
                    } finally {
                        chosen = null;
                    }
                };

                // Inserts the paste as the paste event gave it, as content at the place of the
                // paste. No filter of the paste plugin, of the page or of a plugin changes it: the
                // paste plugin removes each script URL, each meta element and, in Chrome, each
                // style attribute. Only a trusted role gets the keep button:
                // a kept handler can run in the editor, with the session of the user, before any
                // save scan. The code does not judge the kept markup: the choice is of the author
                // (intended).
                var insertAsItCame = function (markup, range) {
                    editor.focus();
                    editor.selection.setRng(range);
                    editor.insertContent(markup, { merge: editor.getParam('paste_merge_formats', true) });
                };

                // Shows each removed item as text, and asks the author what to paste.
                var ask = function (items, without, asItCame, internal) {
                    var range = editor.selection.getRng().cloneRange(), choice = null, canKeep = trusted;
                    var choose = function (name) { return function () { choice = name; dialog.close(); }; };
                    var html = '<p style="margin:0 0 10px;white-space:normal">' +
                        editor.dom.encode(label('intro', 'The paste holds these items. They can run code or hide other markup.') + ' ' +
                            (canKeep ? label('keep_hint', 'The keep button pastes all the markup as it is. Use it only if you know what each item does.') : label('no_keep_hint', 'Your role cannot keep them.'))) + '</p>';
                    for (var i = 0; i < items.length; i++) {
                        html += '<pre class="cama-paste-item" style="margin:0 0 6px;font-family:monospace;white-space:pre-wrap;overflow-wrap:anywhere">' + editor.dom.encode(items[i]) + '</pre>';
                    }
                    var buttons = [{ text: label('remove', 'Paste without them'), subtype: 'primary', classes: 'cama-paste-remove', onclick: choose('remove') }];
                    if (canKeep) buttons.push({ text: label('keep', 'Keep them'), classes: 'cama-paste-keep', onclick: choose('keep') });
                    buttons.push({ text: label('cancel', 'Cancel'), classes: 'cama-paste-cancel', onclick: choose('cancel') });
                    // The box of the items has a fixed size and scrolls. Else the window takes the
                    // width of the longest item.
                    var width = Math.min(640, Math.max(280, window.innerWidth - 40));
                    var height = Math.min(320, Math.max(160, window.innerHeight - 200));
                    asking = true;
                    var dialog = editor.windowManager.open({
                        title: label('title', 'Paste with code'),
                        width: width,
                        height: height,
                        html: '<div class="cama-paste-dialog" style="width:' + width + 'px;height:' + height + 'px;overflow:auto;padding:12px;box-sizing:border-box">' + html + '</div>',
                        buttons: buttons,
                        onclose: function () {
                            asking = false;
                            // The timer does not run for an editor that the page removed. When the
                            // filtered paste holds nothing that the editor inserts, the default choice
                            // runs no paste, and a selected text stays (intended). The paste plugin
                            // removes each meta element, and Chrome puts one before copied markup.
                            if (choice === 'keep') {
                                tinymce.util.Delay.setEditorTimeout(editor, function () { insertAsItCame(asItCame, range); }, 0);
                            } else if (choice === 'remove' && without && /[^\t\n\f\r ]/.test(asTheEditorReads(without))) {
                                tinymce.util.Delay.setEditorTimeout(editor, function () { pasteChosen(without, internal, range); }, 0);
                            }
                        }
                    });
                };

                editor.on('PastePreProcess', function (e) {
                    if (chosen !== null) { e.content = chosen; return; }
                    // TinyMCE calls each later paste listener, also for a paste that the editor
                    // does not insert. So each paste is filtered first.
                    var asItCame = e.content, without = filterPaste(asItCame);
                    if (without.content !== null) e.content = without.content;
                    // A second insert moves the content under the place of the first paste.
                    if (asking) { e.preventDefault(); return; }
                    // No question about a paste that an earlier listener cancelled, such as the
                    // paste_preprocess filter of a page. The editor inserts nothing of it.
                    if (e.isDefaultPrevented()) return;
                    if (without.items.length === 0) return;
                    // For a role with no keep button, no question when the filter changes nothing
                    // that the editor inserts: the editor then removes each item itself.
                    if (!trusted && asTheEditorReads(asItCame) === asTheEditorReads(without.content)) return;
                    e.preventDefault();
                    ask(without.items, without.content, pasteAsGiven, e.internal);
                });
            });

            editor.addMenuItem('append_line', {
                text: 'New line at the end',
                context: 'insert',
                onclick: function () { editor.dom.add(editor.getBody(), 'p', {}, '-New line-');  }
            });
            editor.addMenuItem('add_line', {
                text: 'New line',
                context: 'insert',
                onclick: function () { editor.insertContent('<p>-New line-</p>');  }
            });

            // eval all extra setups
            for(var ff in tinymce_global_settings["setups"]) tinymce_global_settings["setups"][ff](editor);

            editor.on('postRender', function(e) {
                editor.settings.onPostRender(editor);
                // eval all extra setups
                for(var ff in tinymce_global_settings["post_render"]) tinymce_global_settings["post_render"][ff](editor);
            });

            editor.on('init', function(e) {
                for(var ff in tinymce_global_settings["init"]) tinymce_global_settings["init"][ff](editor);

                // Content guard for the cold-boot / background-tab init race: when the edit form is
                // opened in a background tab on a cold server, the browser throttles the tab and
                // TinyMCE can initialize empty even though the server rendered the post content into
                // the textarea -- the field's live value is blanked before TinyMCE reads it. The
                // DOM still holds the server value in `defaultValue`, so restore it when the editor
                // came up empty but the server value did not. Skip Translatable clones and encoded
                // multi-language values (leading `<!--:`), whose per-locale decoding Translatable owns.
                var ta = document.getElementById(editor.id);
                if (ta && !ta.classList.contains('translate-item') &&
                    (editor.getContent() || '').length === 0 &&
                    (ta.defaultValue || '').length > 0 &&
                    ta.defaultValue.indexOf('<!--:') !== 0) {
                    editor.setContent(ta.defaultValue);
                    editor.save();
                }
            });
        },
        onPostRender: function(editor){}
    };
    for(var ff in tinymce_global_settings["settings"]) tinymce_global_settings["settings"][ff](settings, def);
    return $.extend({}, def, settings);
}