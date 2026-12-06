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

            // A paste brings markup from another page. A page can put any markup on the clipboard,
            // and a browser copies the on* attributes of a selection. The settings above give all
            // attributes to some elements, so a pasted handler stayed. It ran in the document of the
            // editor, which has the origin of the admin page, and an admin save stored it. The author
            // did not write this markup and does not see it. For this reason, a paste loses:
            // - each on* attribute, and each script element (a page can keep scripts).
            // - each comment, CDATA section and processing instruction. The editor reads such a node
            //   to its end, and a browser can end it at the first ">" ("<!--->") and read markup after it.
            // - each attribute whose name starts with "data-mce-". The editor writes such an attribute
            //   back under another name: the media plugin writes data-mce-p-onerror as onerror.
            // - each srcdoc attribute, and each script URL in a URL attribute. A paste also loses a
            //   script URL in the to, from, by or values attribute of an SVG animation, which puts its
            //   value into href.
            // - each base element, and each meta element with a refresh. The page that shows the
            //   content resolves its relative URLs, also the src of a script, against the base. A
            //   refresh sends the visitor to another page. The editor keeps both in media content.
            // Content that the author writes, also in the source view, does not change (the remedy
            // rule in docs/security/permissions.md).
            // - The listener is added at PreInit, after the plugins add theirs. The filters of the
            //   paste plugin and the paste_preprocess setting of the page thus run first. In a WebKit
            //   browser, the paste plugin removes style attributes from tags, which can make an on*
            //   name from one that spelled none. At PastePostProcess, the markup is already in the
            //   document of the editor.
            // - The markup is parsed with a new schema and no validation. The media plugin makes the
            //   content of video, audio and object raw text in the schema of the editor. A browser
            //   reads that content as markup. The insert of the editor validates the markup later.
            // - The schema of the editor ends that raw text at the first end tag of its element. That
            //   end tag can also be in an attribute value, or in the raw text of an iframe or a style
            //   element. The editor reads the markup after that end tag as markup. So a paste with such
            //   an element is written again, which escapes "<" in text and attribute values. With a
            //   PastePostProcess listener of a page, the paste plugin reads the markup back from the
            //   DOM. An old browser then writes "<" in an attribute value as it is, and the filter does
            //   not guard against that (intended).
            // - The text of an iframe, a style or another raw text element is written as it is. It can
            //   hold such an end tag, and a browser reads it as markup inside an svg or a math element.
            //   So a paste also loses each raw text element whose text holds "<".
            // - In media content, a paste keeps a link element, a plaintext element and a style element
            //   whose text holds no "<" (intended). They run no script. Outside media content, the
            //   editor removes them from a paste.
            // - A drag from another text editor holds the DOM markup of that editor. There a video,
            //   audio, object, embed or iframe element is a placeholder of the media plugin. The
            //   filter makes the element from its placeholder again, as the serializer of that plugin
            //   does, and then reads it as any pasted media element.
            // - That markup also holds helper elements, which have a data-mce-bogus attribute. The
            //   filter removes such an element as the parser of the editor does. Else the element
            //   loses the attribute and becomes content.
            // - A paste with nothing to remove and with no video, audio or object element is not changed.
            editor.on('PreInit', function () {
                editor.on('PastePreProcess', function (e) {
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
                    var root = parse(e.content);
                    var urlAttribute = /^(src|href|data|background|formaction|poster|xlink:href|action)$/i;
                    // An SVG set or animate element puts the value of these attributes into another
                    // attribute, such as href.
                    var animationAttribute = /^(to|from|by|values)$/i;
                    var removed = [], unwrapped = [], changed = false;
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
                    // A placeholder of the media plugin holds most attributes of its media element in
                    // data-mce-p- attributes, and the content in data-mce-html. The markup of the
                    // element is parsed again, so the walk below reads all of it.
                    var placeholders = [];
                    for (var found = root.firstChild; found; found = found.walk()) {
                        if (found.type === 1 && /^(video|audio|object|embed|iframe)$/.test(found.attr('data-mce-object'))) placeholders.push(found);
                    }
                    for (var p = 0; p < placeholders.length; p++) {
                        var placeholder = placeholders[p], mediaName = placeholder.attr('data-mce-object');
                        var media = new tinymce.html.Node(mediaName, 1), endTag = '</' + mediaName + '>';
                        // The placeholder of an iframe is a span around a preview, which has the size.
                        var sized = /mce-preview-object/.test(placeholder.attr('class')) ? placeholder.firstChild : placeholder;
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
                        if (node.name === 'script' || node.name === 'base' || metaRefresh(node) ||
                            node.type === 4 || node.type === 7 || node.type === 8) {
                            removed.push(node);
                        } else if (node.type === 3 && node.parent.name !== 'script' &&
                                   special[node.parent.name] && node.value.indexOf('<') >= 0) {
                            // The serializer writes raw text as it is.
                            removed.push(node.parent);
                        } else if (marked === 'all' ||
                                   (marked && (special[node.name] || rawInEditor.indexOf(node.name) >= 0))) {
                            // As the parser of the editor: it removes this helper element with its
                            // content. An unwrap would write the raw text as markup.
                            removed.push(node);
                        } else if (marked) {
                            // As the parser of the editor: it keeps only the content.
                            unwrapped.push(node);
                        } else if (node.type === 1 && node.attributes) {
                            if (rawInEditor.indexOf(node.name) >= 0) changed = true;
                            for (var i = node.attributes.length - 1; i >= 0; i--) {
                                var name = node.attributes[i].name, value = node.attributes[i].value;
                                var useTarget = node.name === 'use' && /^(xlink:)?href$/i.test(name);
                                if (/^(on|data-mce-|srcdoc$)/i.test(name) ||
                                    ((urlAttribute.test(name) || animationAttribute.test(name)) && scriptUrl(value)) ||
                                    ((useTarget || animationAttribute.test(name)) && dataUrl(value))) {
                                    // Not node.attr(name, null): of two attributes with one name, it
                                    // removes only the last, and a browser uses the first.
                                    node.attributes.splice(i, 1);
                                    delete node.attributes.map[name];
                                    changed = true;
                                }
                            }
                        }
                    }
                    if (!changed && removed.length === 0 && unwrapped.length === 0) return;
                    // Collect first: remove() unlinks a node, and a walk from an unlinked node stops.
                    for (var u = 0; u < unwrapped.length; u++) unwrapped[u].unwrap();
                    for (var j = 0; j < removed.length; j++) removed[j].remove();
                    e.content = serializer.serialize(root);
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