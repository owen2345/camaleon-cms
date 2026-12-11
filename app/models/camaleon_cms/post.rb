module CamaleonCms
  class Post < CamaleonCms::PostDefault
    include CamaleonCms::CategoriesTagsForPosts
    include CamaleonCms::ContentShortcodeGate
    # set_setting and set_settings define post configuration for current post
    # possible key values (String):
    #   has_content, boolean (default true)
    #   has_summary, boolean (default true)
    #   has_seo, boolean (default true)
    #   has_picture, boolean (default true)
    #   has_template, boolean (default false)
    #   has_comments, boolean (default false)
    #
    #   the following is still used if post type was inactivated layout and overwritten by dropdown in post view
    #   default_layout:  (string) (default layout)
    #
    #   the following is still used if post type was inactivated template and overwritten by dropdown in post view
    #   default_template:  (string) (default template)
    #   has_layout:  (boolean) (default false)
    #   skip_fields:  (array) (default empty) array of custom field keys to avoid for this post,
    #     sample: ["subtitle", "icon"]
    include CamaleonCms::SettingsMethods

    # Structural, non-executable markup that long-form post content legitimately uses but the
    # sanitizer default drops. Superset of the default so upstream security additions are inherited.
    SANITIZE_EXTRA_TAGS = %w[table thead tbody tfoot tr td th caption col colgroup
                             figure figcaption u s hr].freeze
    # These attributes are allowed knowing what they cost, none of which is script execution:
    # `style` is CSS-scrubbed by the gate's scrubber (expression(), url(javascript:) and friends
    # register as removals) but permits absolutely-positioned overlays; `id` widens DOM clobbering,
    # which the scrubber's own default `name` already opened; and `target` without a forced
    # `rel=noopener` is reverse tabnabbing on browsers predating the implicit default. The trade
    # is deliberate: an untrusted author whose content needs more than this list has the save
    # refused, and the role that wants more grants post_content_unfiltered_html.
    SANITIZE_EXTRA_ATTRIBUTES = %w[id style target rel colspan rowspan].freeze
    CONTENT_ALLOWED_TAGS = (ActionController::Base.helpers.sanitizer_vendor.safe_list_sanitizer
                              .allowed_tags.to_a + SANITIZE_EXTRA_TAGS).uniq.freeze
    CONTENT_ALLOWED_ATTRIBUTES = (ActionController::Base.helpers.sanitizer_vendor.safe_list_sanitizer
                                    .allowed_attributes.to_a + SANITIZE_EXTRA_ATTRIBUTES).uniq.freeze

    # The statuses a post can hold, the ones the post editor lets an author submit, and the ones a
    # trashed post may return to. `draft_child` is restorable so a trashed autosave buffer comes back
    # as its parent's buffer, not a standalone post that collides with the parent; `trash` is left by
    # its own action. The admin post save holds a submitted status to EDITOR_STATUSES.
    STATUSES = %w[published pending draft draft_child trash].freeze
    EDITOR_STATUSES = %w[published pending draft].freeze
    RESTORABLE_STATUSES = (STATUSES - %w[trash]).freeze

    # Metas and options the engine maintains itself and never takes from a request: the visit and
    # comment counters (`increment_visits!`, PostComment), and the statuses `trash` and the drafts
    # buffer remember (`status_default`, `draft_status`). `_`-prefixed metas (`_default` holds the
    # whole options hash) are engine-owned too, by prefix.
    ENGINE_META_KEYS = %w[visits comments_count].freeze
    ENGINE_OPTION_KEYS = %w[status_default draft_status].freeze

    # Opt-out for trusted server-side pipelines (imports, seeds, plugin code) that would otherwise
    # be sanitized by the fail-closed default. Exposed as a reader plus a bang enabler and NO
    # `unfiltered_content=` writer, so `assign_attributes`/mass assignment cannot reach it — only
    # explicit server-side code calling `post.unfiltered_content!` can.
    #
    # It is sticky for the lifetime of the object, not for one save: an instance that has been
    # opted out stays opted out for every subsequent save of that instance. That is what a
    # pipeline staging a record over several steps wants; code that needs the opt-out to apply
    # once should not reuse the instance afterwards.
    attr_reader :unfiltered_content

    def unfiltered_content!
      @unfiltered_content = true
      self
    end

    # The error messages of the two content checks of a save: the markup scan and the shortcode gate.
    # The draft save calls this method, because it stores a draft buffer with no validation. Each
    # check adds its error to the record, as a validation does. The post save does not check content
    # that it does not change. So a draft buffer that holds the stored content of its post gets no
    # check either.
    def content_check_messages
      return [] if draft_child? && parent.present? && content == parent.content

      before = errors.full_messages
      reject_untrusted_dangerous_content
      cama_reject_unauthorized_shortcodes(%i[content])
      errors.full_messages - before
    end

    alias_attribute :post_type_id, :taxonomy_id
    default_scope -> { where(post_class: 'Post').order(post_order: :asc, created_at: :desc) }

    validate :reject_untrusted_dangerous_content, on: %i[create update]
    # Shortcodes in post content are expanded by do_shortcode at render (PostDecorator#the_content),
    # an end-run around post_content_unfiltered_html; gate authorship behind content_shortcodes.
    gate_content_shortcodes :content

    # DEPRECATED
    has_many :post_relationships, class_name: 'CamaleonCms::PostRelationship', foreign_key: :objectid,
                                  dependent: :destroy, inverse_of: :post
    has_many :post_types, class_name: 'CamaleonCms::PostType', through: :post_relationships, source: :post_type
    # END DEPRECATED

    has_many :term_relationships, foreign_key: :objectid, dependent: :destroy, inverse_of: :object
    has_many :categories, class_name: 'CamaleonCms::Category', through: :term_relationships, source: :term_taxonomy
    has_many :post_tags, class_name: 'CamaleonCms::PostTag', through: :term_relationships, source: :term_taxonomy
    has_many :comments, class_name: 'CamaleonCms::PostComment', dependent: :destroy
    has_many :drafts, -> { where(status: 'draft_child') }, class_name: 'CamaleonCms::Post', inverse_of: :parent,
                                                           foreign_key: :post_parent, dependent: :destroy
    has_many :children, class_name: 'CamaleonCms::Post', foreign_key: :post_parent, dependent: :destroy,
                        primary_key: :id, inverse_of: :parent

    belongs_to :owner, class_name: CamaManager.get_user_class_name.to_s, foreign_key: :user_id, optional: true,
                       inverse_of: :all_posts
    belongs_to :parent, class_name: 'CamaleonCms::Post', foreign_key: :post_parent, optional: true,
                        inverse_of: :children
    belongs_to :post_type, foreign_key: :taxonomy_id, inverse_of: :posts, optional: true

    scope :visible_frontend, -> { where(status: 'published') }
    scope :public_posts, lambda {
                           visible_frontend.where(visibility: ['public', ''])
                         } # public posts (not passwords, not privates)
    scope :private_posts, -> { where(visibility: 'private') } # public posts (not passwords, not privates)

    scope :trash, -> { where(status: 'trash') }
    scope :no_trash, -> { where.not(status: 'trash') }
    scope :published, -> { where(status: 'published') }
    scope :root_posts, -> { where(post_parent: [nil, '']) }
    scope :drafts, -> { where(status: %w[draft draft_child]) }
    scope :pending, -> { where(status: 'pending') }
    scope :latest, -> { reorder(created_at: :desc) }
    # `preload`, not `includes`: frontend listings run `the_posts` through this scope. If it were
    # `includes`, a caller that later chains a join/`eager_load`/hash-`where` on one of these tables
    # (e.g. PostDecorator#the_related_posts joins :categories) would flip the relation to
    # `eager_loading?` -- one multi-way LEFT JOIN that loads a PARTIAL categories set per post and
    # duplicates rows in `pluck`/`count`. `preload` issues separate queries, never merged into a join.
    scope :with_eager, -> { preload(:metas, :categories, :post_tags, post_type: :metas) }

    validates_with CamaleonCms::PostUniqValidator
    attr_accessor :show_title_with_parent

    before_create :fix_post_order, if: ->(p) { p.post_order.blank? || p.post_order == 0 }
    before_save :set_published_at_on_publish

    # return all parents for current page hierarchy ordered bottom to top
    def parents
      cama_fetch_cache("parents_#{id}") do
        res = []
        p = parent
        while p
          res << p
          p = p.parent
        end
        res
      end
    end

    # return all children elements for current post (page hierarchy)
    def full_children
      cama_fetch_cache("full_children_#{id}") do
        res = children.to_a
        res.each { |c| res += c.full_children }
        res
      end
    end

    # Return the post type of this post (DEPRECATED), though used yet in migration, so let it stay
    def get_post_type_depre
      post_types.reorder(nil).first
    end

    # Check if this post was published
    def published?
      status == 'published'
    end

    # Check if this post is in the pending status
    def pending?
      status == 'pending'
    end

    # Check if this post is in the draft status
    def draft?
      %w[draft draft_child].include?(status)
    end

    def draft_child?
      status == 'draft_child'
    end

    # Check if this post is in the trash status
    def trash?
      status == 'trash'
    end

    # Check if the current post can manage content
    # return boolean
    def manage_content?(posttype = nil)
      get_option('has_content', (posttype || post_type).get_option('has_content', true))
    end

    # return boolean
    def manage_layout?(posttype = nil)
      get_option('has_layout', (posttype || post_type).get_option('has_layout', false))
    end

    # Check if current post can manage template
    # return boolean
    def manage_template?(posttype = nil)
      get_option('has_template', (posttype || post_type).get_option('has_template', true))
    end

    # Check if the current post can manage summary
    # return boolean
    def manage_summary?(posttype = nil)
      get_option('has_summary', (posttype || post_type).get_option('has_summary', true))
    end

    # Check if the current post can manage picture
    # return boolean
    def manage_picture?(posttype = nil)
      get_option('has_picture', (posttype || post_type).get_option('has_picture', true))
    end

    # Check if the current post can manage comments
    # return boolean
    def manage_comments?(posttype = nil)
      get_option('has_comments', (posttype || post_type).get_option('has_comments', false))
    end

    # Check if the post can be commented
    # sample: @post.can_commented?
    # to enable comments for current post, use this: post.set_meta('has_comments', '1').
    # Note: Parent PostType should be enabled for comments too: post_type.set_option('has_comments', true)
    # @return [TrueClass, FalseClass]
    def can_commented?
      manage_comments? && get_meta('has_comments').to_s == '1'
    end

    # check if is required picture for current post
    def is_required_picture?
      post_type.get_option('is_required_picture', false)
    end

    # put a new order position for this post
    # new_order_position: (Integer) position number
    # return nil
    def set_position(new_order_position)
      update_column(:post_order, new_order_position) # rubocop:disable Rails/SkipsModelValidations
    end

    # save the summary for current post
    # summary: Text String without html
    def set_summary(summary)
      set_meta('summary', summary)
    end

    # check if current post permit manage seo attrs
    # has_keywords: used until next version (deprecated to use has_seo)
    # return boolean
    def manage_seo?(posttype = nil)
      get_option('has_seo', get_option('has_keywords', false)) || (posttype || post_type).manage_seo?
    end
    alias manage_keywords? manage_seo? # method name deprecated to use manage_seo?

    # save the thumbnail url for current post
    # thumb_url: String url
    def set_thumb(thumb_url)
      set_meta('thumb', thumb_url)
    end

    # save the layout name to be used on render this post
    # layout_name: String layout name: my_layout.html.erb => 'my_layout'
    def set_layout(layout_name)
      set_meta('layout', layout_name)
    end

    # return the layout assigned to this post
    # post_type: post type owner of this post
    def get_layout(posttype = nil)
      return get_option('default_layout') unless manage_layout?(posttype)

      get_meta('layout', get_option('default_layout') || (posttype || post_type).get_option('default_layout', nil))
    end

    # return the template assigned to this post
    # verify default template defined in post type
    # post_type: post type owner of this post
    def get_template(posttype = nil)
      return get_option('default_template') unless manage_template?(posttype)

      get_meta('template',
               get_option('default_template') || (posttype || post_type).get_option('default_template', nil))
    end

    # increment the counter of visitors
    def increment_visits!
      set_meta('visits', total_visits + 1)
    end

    # return the quantity of visits for this post
    def total_visits
      get_meta('visits', 0).to_i
    end

    # return the quantity of comments for this post
    # TODO comments count to move into cache counter
    def total_comments
      get_meta('comments_count', 0).to_i
    end

    # The decorator for this post: the one its post type names through the cama_post_decorator_class
    # option, held to CamaleonCms::PostDecorator subclasses (PostType#post_decorator_class), or the
    # default for a post without a post type. A lookup that fails (an options row that is not a JSON
    # object, a failing query) falls back to the default too, and logs why.
    # sample: my_post_type.set_option('cama_post_decorator_class', 'ProductDecorator')
    # Sample: https://github.com/owen2345/camaleon-ecommerce/tree/master/app/decorators/
    def decorator_class
      post_type&.post_decorator_class || CamaleonCms::PostDecorator
    rescue StandardError => e
      Rails.logger.warn("Camaleon CMS - post #{id}: decorator lookup failed (#{e.class}: " \
                        "#{e.message.to_s.truncate(200)}); decorating with the default")
      CamaleonCms::PostDecorator
    end

    private

    def trusted_for_unfiltered_html?
      user = CurrentRequest.user
      site = CurrentRequest.site
      # Fail closed (sanitize) when either user or site context is missing - e.g. background jobs, rake tasks
      # or the console. Guarding the site too avoids a NoMethodError from Ability#initialize (which dereferences
      # the site for non-admin users) that would otherwise abort the whole save.
      return false if user.blank? || site.blank?

      CamaleonCms::Ability.new(user, site).can?(:post_content_unfiltered_html, post_type)
    end

    # Security (scan-and-reject policy): content an untrusted author is not permitted to write is
    # refused with a validation error -- never sanitized or rewritten -- so stored content always
    # equals authored content and the frontend may render it verbatim. The guard on
    # `content_changed?` deliberately leaves pre-gate stored content editable (a title fix on an
    # old post must not brick it); `rake camaleon_cms:security:scan_content` lists such content.
    def reject_untrusted_dangerous_content
      return unless new_record? || content_changed?
      return if content.blank?
      # The explicit pipeline opt-out short-circuits before the Ability lookup below.
      return if unfiltered_content
      # Check trust only once we know there is content to gate, so unchanged/blank updates never pay for
      # building an Ability (a role-meta DB lookup) on every save.
      return if trusted_for_unfiltered_html?

      # Distinguish an over-size refusal from a disallowed-markup refusal (audit M16): an over-size
      # value can be perfectly clean, so the markup message (scripts/handlers/embeds) would misdescribe
      # it and send the author hunting for markup that is not there.
      if CamaleonCms::UnsafeMarkup.too_large?(content)
        errors.add(:content, cama_content_rejection_message('content_too_large'))
      elsif CamaleonCms::UnsafeMarkup.unsafe_html?(
        content, tags: CONTENT_ALLOWED_TAGS, attributes: CONTENT_ALLOWED_ATTRIBUTES
      )
        errors.add(:content, cama_content_rejection_message('content_rejected'))
      end
    end

    # Only en.yml carries these keys while the process locale follows the current admin/site
    # language — fall back to English rather than emit "translation missing".
    def cama_content_rejection_message(key)
      full_key = "camaleon_cms.admin.post.message.#{key}"
      I18n.t(full_key, default: I18n.t(full_key, locale: :en))
    end

    # calculate a post order when it is empty
    def fix_post_order
      last_post = post_type.posts.where.not(id: nil).last
      self.post_order = last_post.present? ? (last_post.post_order || 0) + 1 : 1
    end

    # Stamp the publish time at the moment a post becomes published without an explicit date --
    # the admin Publish action, or any save that transitions the status to 'published'. Keyed to
    # the status change (or the record being born published), not to every save, so a post created
    # as a draft keeps a nil published_at until it is actually published, a caller-supplied date
    # (e.g. a scheduled post) is preserved, and later edits of an already-published post keep the
    # original date.
    def set_published_at_on_publish
      return unless status == 'published' && published_at.blank?
      return unless new_record? || will_save_change_to_status?

      self.published_at = Time.current.utc
    end
  end
end
