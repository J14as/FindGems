# Idempotent seed data for Find Gems
puts "Seeding Find Gems..."

# 1. Curator Admin Account
curator = User.find_or_initialize_by(email_address: "curator@findgems.dev")
curator.password = "password123"
curator.password_confirmation = "password123"
curator.admin = true
curator.save!

# 2. Categories
categories_data = [
  {
    name: "Performance & Database",
    slug: "performance-database",
    icon: "bolt",
    description: "Detect N+1 queries, eliminate unused eager loading, auto-preload associations, and keep production schema migrations zero-downtime."
  },
  {
    name: "Background Jobs & Scheduling",
    slug: "background-jobs-scheduling",
    icon: "queue",
    description: "Reliable asynchronous job queues, recurring cron scheduling, retries, and Postgres-backed or Redis-backed worker engines."
  },
  {
    name: "Authentication & Authorization",
    slug: "authentication-authorization",
    icon: "shield",
    description: "User authentication flows, OAuth, session management, policy-based authorization, and multi-tenant permission modeling."
  },
  {
    name: "Search & Filtering",
    slug: "search-filtering",
    icon: "search",
    description: "PostgreSQL full-text search, trigram fuzzy matching, complex query-string filtering, and typo-tolerant instant search."
  },
  {
    name: "API, HTTP & Rate Limiting",
    slug: "api-http-rate-limiting",
    icon: "globe",
    description: "Rack middleware throttling, resilient HTTP clients with retries, and high-speed JSON serialization for APIs."
  },
  {
    name: "File Uploads & PDF Generation",
    slug: "file-uploads-pdf-generation",
    icon: "document",
    description: "Direct-to-S3 streaming file uploads, background image processing, and headless Chromium or wkhtmltopdf PDF rendering."
  },
  {
    name: "Payments & Billing",
    slug: "payments-billing",
    icon: "credit-card",
    description: "Payment gateway integrations, SaaS subscriptions, Stripe/Paddle checkout flows, webhooks, and multi-currency money math."
  },
  {
    name: "Pagination, Testing & Dev Tools",
    slug: "pagination-testing-dev-tools",
    icon: "wrench",
    description: "Ultra-fast pagination, RSpec testing suites, factories, and interactive Rails debugging consoles."
  }
]

categories = {}
categories_data.each do |attrs|
  cat = Category.find_or_initialize_by(slug: attrs[:slug])
  cat.assign_attributes(attrs)
  cat.save!
  categories[attrs[:slug]] = cat
end

# Helper to upsert gem + weighted feature tags
def seed_gem!(category:, attrs:, tags:)
  gem_record = RubyGem.find_or_initialize_by(name: attrs[:name])
  gem_record.assign_attributes(attrs.merge(category: category))
  gem_record.save!

  desired_ids = []
  tags.each do |tag_name, score|
    tag = FeatureTag.where("LOWER(name) = LOWER(?)", tag_name).first_or_create!(name: tag_name)
    gf = gem_record.gem_features.find_or_initialize_by(feature_tag: tag)
    gf.relevance_score = score
    gf.save!
    desired_ids << tag.id
  end
  gem_record.gem_features.where.not(feature_tag_id: desired_ids).destroy_all
  gem_record.refresh_search_vector!
end

# 3. Curated RubyGems (19 gems across 6 categories)

# --- Performance & Database ---
seed_gem!(
  category: categories["performance-database"],
  attrs: {
    name: "bullet",
    tagline: "Kill N+1 queries and unused eager loading while developing and testing Rails apps.",
    install_command: "bundle add bullet --group development,test",
    latest_version: "8.0.1",
    downloads_count: 112_400_000,
    last_release_at: 2.months.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/bullet",
    github_url: "https://github.com/flyerhzm/bullet",
    official_docs_url: "https://github.com/flyerhzm/bullet#readme",
    problem_solved: <<~MD,
      ActiveRecord lazy loading makes it dangerously easy to introduce **N+1 queries**—firing one query for a parent list and `N` additional SQL queries inside a view loop. Conversely, over-eager `includes(...)` calls waste memory and SQL joins when an association is never accessed.

      `bullet` monitors ActiveRecord queries per request in development and test suites, surfacing actionable alerts (footer banner, browser alert, Rails log, or RSpec/Minitest failure) telling you the exact `includes` to add or remove.
    MD
    quick_start_guide: <<~MD,
      ### 1. Configure Development Alerts
      ```ruby
      # config/environments/development.rb
      config.after_initialize do
        Bullet.enable = true
        Bullet.rails_logger = true
        Bullet.add_footer = true
        Bullet.n_plus_one_query_enable = true
        Bullet.unused_eager_loading_enable = true
      end
      ```

      ### 2. Fail CI Tests on Regressions (Optional)
      ```ruby
      # test/test_helper.rb or spec/rails_helper.rb
      Bullet.enable = true
      Bullet.raise = true # Raises Bullet::Notification::UnoptimizedQueryError
      ```
    MD
    when_to_use: <<~MD,
      - **Use `bullet`** when you want fast, noisy feedback in development and want to catch both missing `includes` *and* unused eager loads.
      - **Watch out for false positives** in complex partial/view-component rendering or polymorphic associations; use `Bullet.add_safelist` sparingly.
      - **Consider `prosopite`** if you need SQL-level N+1 detection that works across raw SQL, `ActiveRecord::Relation#load_async`, and multi-threaded code where Bullet's object-level tracking misses queries.
    MD
    rails_builtin_alternative: <<~MD
      Rails 6.1+ includes native `strict_loading` (`config.active_record.action_on_strict_loading_violation = :log` or `:raise`). While `strict_loading` is zero-dependency and great for enforcing explicit eager loading per-model or per-relation, it does **not** detect *unused* eager loading or suggest exact `includes` fixes like `bullet` does.
    MD
  },
  tags: {
    "N+1 query detection" => 100,
    "unused eager loading" => 95,
    "ActiveRecord profiling" => 85,
    "SQL optimization" => 80
  }
)

seed_gem!(
  category: categories["performance-database"],
  attrs: {
    name: "prosopite",
    tagline: "Zero-false-positive N+1 query detector for Rails via SQL query fingerprinting.",
    install_command: "bundle add prosopite --group development,test",
    latest_version: "2.1.0",
    downloads_count: 1_950_000,
    last_release_at: 4.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/prosopite",
    github_url: "https://github.com/charkost/prosopite",
    official_docs_url: "https://github.com/charkost/prosopite#readme",
    problem_solved: <<~MD,
      Traditional object-level N+1 detectors can miss queries issued inside service objects, serializers, or raw `find_by_sql` calls, and can occasionally emit false positives.

      `prosopite` hooks into `ActiveSupport::Notifications` (`sql.active_record`) and fingerprints actual SQL queries executed during a request or background job. Whenever the exact same normalized SQL pattern with identical call stacks repeats, it flags a genuine N+1 query.
    MD
    quick_start_guide: <<~MD,
      ### Enable in Development Controller Hook
      ```ruby
      # app/controllers/application_controller.rb
      if Rails.env.local?
        around_action :n_plus_one_detection

        def n_plus_one_detection
          Prosopite.scan
          yield
        ensure
          Prosopite.finish
        end
      end
      ```

      ### Configure Notification Channel
      ```ruby
      # config/initializers/prosopite.rb
      if Rails.env.local?
        Prosopite.rails_logger = true
        Prosopite.raise = Rails.env.test?
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Choose `prosopite` over `bullet`** when you run background jobs, GraphQL resolvers, or JSON serializers where Bullet misses N+1s or triggers false positives.
      - **Choose `bullet`** if you also want warnings for *unused* eager loading.
    MD
    rails_builtin_alternative: <<~MD
      Rails native `strict_loading` stops lazy loading at the ActiveRecord association layer, whereas `prosopite` inspects actual SQL execution patterns—catching N+1s caused by custom `where(...)` loops or `.count` calls that `strict_loading` won't intercept.
    MD
  },
  tags: {
    "N+1 query detection" => 96,
    "SQL fingerprinting" => 95,
    "ActiveRecord profiling" => 85,
    "CI performance gate" => 75
  }
)

seed_gem!(
  category: categories["performance-database"],
  attrs: {
    name: "goldiloader",
    tagline: "Automatic just-in-time Rails association eager loading with zero manual includes.",
    install_command: "bundle add goldiloader",
    latest_version: "6.0.0",
    downloads_count: 8_700_000,
    last_release_at: 3.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/goldiloader",
    github_url: "https://github.com/salsify/goldiloader",
    official_docs_url: "https://github.com/salsify/goldiloader#readme",
    problem_solved: <<~MD,
      In large Rails codebases with deeply nested partials, GraphQL fields, or conditional views, maintaining manual `.includes(...)` lists across controllers becomes brittle and couples controller queries to view templates.

      `goldiloader` transparently auto-eager-loads associations across all sibling records the moment an association is accessed on any record in a loaded collection—preventing N+1 queries automatically in production.
    MD
    quick_start_guide: <<~MD,
      ### Zero-Config Activation
      Once added to your `Gemfile`, `goldiloader` activates automatically across ActiveRecord relations:
      ```ruby
      # Controller just loads users:
      @users = User.active.limit(50)

      # View accesses user.profile & user.posts:
      # Goldiloader loads all 50 profiles in 1 query on the first access!
      @users.each { |u| u.profile.bio }
      ```

      ### Opt-Out for Specific Associations
      ```ruby
      class Organization < ApplicationRecord
        has_many :audit_logs, auto_include: false
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `goldiloader`** for GraphQL APIs, complex admin dashboards, or legacy monoliths where view rendering dynamically branches across dozens of associations.
      - **Avoid** if you prefer explicit query contracts via `strict_loading` or want strict control over memory allocation on massive associations.
    MD
    rails_builtin_alternative: <<~MD
      Rails has no automatic runtime eager loader; Rails 7/8 intentionally encourages the opposite approach (`strict_loading` + explicit `includes`/`preload`). `goldiloader` fills the gap when explicit preloading across dynamic view trees is impractical.
    MD
  },
  tags: {
    "eager loading" => 100,
    "N+1 query prevention" => 95,
    "automatic preloading" => 92,
    "GraphQL performance" => 80
  }
)

seed_gem!(
  category: categories["performance-database"],
  attrs: {
    name: "strong_migrations",
    tagline: "Catch unsafe database migrations in development before they lock production tables.",
    install_command: "bundle add strong_migrations",
    latest_version: "2.2.0",
    downloads_count: 42_500_000,
    last_release_at: 1.month.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/strong_migrations",
    github_url: "https://github.com/ankane/strong_migrations",
    official_docs_url: "https://github.com/ankane/strong_migrations#readme",
    problem_solved: <<~MD,
      Seemingly innocent Rails migrations—like `remove_column`, `add_index` without `algorithm: :concurrently`, or changing a column type—acquire `ACCESS EXCLUSIVE` locks in PostgreSQL, causing production request queues and 502 outages during deploys.

      `strong_migrations` intercepts dangerous migration operations during `rails db:migrate` in development/test and explains the exact zero-downtime multi-step pattern to follow instead.
    MD
    quick_start_guide: <<~MD,
      ### 1. Run the Generator
      ```bash
      bin/rails generate strong_migrations:install
      ```

      ### 2. Follow Safe Migration Recipes (e.g., Concurrent Index)
      ```ruby
      class AddIndexToOrdersUserId < ActiveRecord::Migration[8.1]
        disable_ddl_transaction!

        def change
          add_index :orders, :user_id, algorithm: :concurrently
        end
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Essential** for any production Rails app running PostgreSQL or MySQL with zero-downtime rolling deployments.
      - Wrap intentional overrides with `safety_assured { ... }` only on brand-new or tiny tables.
    MD
    rails_builtin_alternative: <<~MD
      Rails provides `disable_ddl_transaction!` and `algorithm: :concurrently`, plus `ignored_columns` for safe column removal, but Rails does **not** warn developers when they forget them. `strong_migrations` acts as an automated safety guardrail.
    MD
  },
  tags: {
    "zero-downtime migrations" => 100,
    "database locking prevention" => 95,
    "PostgreSQL safety" => 90,
    "schema migrations" => 85
  }
)

# --- Background Jobs & Scheduling ---
seed_gem!(
  category: categories["background-jobs-scheduling"],
  attrs: {
    name: "sidekiq",
    tagline: "High-throughput, multi-threaded background job processing backed by Redis.",
    install_command: "bundle add sidekiq",
    latest_version: "7.3.8",
    downloads_count: 235_000_000,
    last_release_at: 2.weeks.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/sidekiq",
    github_url: "https://github.com/sidekiq/sidekiq",
    official_docs_url: "https://github.com/sidekiq/sidekiq/wiki",
    problem_solved: <<~MD,
      Web requests shouldn't block on sending emails, calling third-party webhooks, or crunching exports. At high job volumes (thousands of jobs per second), database-backed queues can saturate primary Postgres IOPS.

      `sidekiq` uses Redis and multi-threaded Ruby workers to process tens of thousands of jobs per second with exponential backoff retries, dead-letter queues, and a real-time Web UI.
    MD
    quick_start_guide: <<~MD,
      ### 1. Configure Active Job Adapter
      ```ruby
      # config/application.rb
      config.active_job.queue_adapter = :sidekiq
      ```

      ### 2. Define a Native Worker or ActiveJob
      ```ruby
      class InvoiceDeliveryJob
        include Sidekiq::Job
        sidekiq_options queue: :critical, retry: 5

        def perform(invoice_id)
          InvoiceMailer.deliver(invoice_id)
        end
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `sidekiq`** when throughput exceeds hundreds of jobs/sec, you already run Redis, or you need Sidekiq Enterprise features (rate limiting, unique jobs, batches).
      - **Consider `solid_queue` or `good_job`** if you want to eliminate Redis infrastructure and leverage transactional job enqueueing inside PostgreSQL.
    MD
    rails_builtin_alternative: <<~MD
      Rails 8 ships **Solid Queue** as the default database-backed Active Job adapter. Solid Queue eliminates Redis and covers most SaaS workloads cleanly, whereas `sidekiq` remains unmatched for extreme throughput (>5k jobs/sec) and ultra-low Redis latency.
    MD
  },
  tags: {
    "background jobs" => 100,
    "background job retries" => 95,
    "Redis worker queue" => 90,
    "high throughput" => 88
  }
)

seed_gem!(
  category: categories["background-jobs-scheduling"],
  attrs: {
    name: "good_job",
    tagline: "Multithreaded, Postgres-based Active Job backend with built-in cron and Web UI.",
    install_command: "bundle add good_job",
    latest_version: "4.6.0",
    downloads_count: 14_800_000,
    last_release_at: 3.weeks.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/good_job",
    github_url: "https://github.com/bensheldon/good_job",
    official_docs_url: "https://github.com/bensheldon/good_job#readme",
    problem_solved: <<~MD,
      Running Redis purely for background jobs adds operational overhead and breaks database transactionality—a job enqueued inside an `ActiveRecord::Base.transaction` can start executing before the transaction commits!

      `good_job` stores jobs in PostgreSQL using `LISTEN/NOTIFY` and advisory locks, giving you transactional job safety, built-in cron scheduling, batches, concurrency controls, and a full Dashboard UI.
    MD
    quick_start_guide: <<~MD,
      ### 1. Install Migrations & Set Adapter
      ```bash
      bin/rails generate good_job:install
      bin/rails db:migrate
      ```
      ```ruby
      # config/application.rb
      config.active_job.queue_adapter = :good_job
      ```

      ### 2. Built-in Cron Schedule
      ```ruby
      # config/initializers/good_job.rb
      Rails.application.configure do
        config.good_job.enable_cron = true
        config.good_job.cron = {
          nightly_sync: { cron: "0 2 * * *", class: "SyncGemMetadataJob" }
        }
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `good_job`** on PostgreSQL apps that want a mature Dashboard UI, batch workflows, concurrency keys, and transactional enqueueing without Redis.
      - **Note:** Requires PostgreSQL (uses Postgres-specific advisory locks and `LISTEN/NOTIFY`).
    MD
    rails_builtin_alternative: <<~MD
      Rails 8 ships **Solid Queue**, which also uses SQL databases without Redis. Compared to Solid Queue, `good_job` ships a built-in Web Dashboard UI, PostgreSQL `LISTEN/NOTIFY` instant wakeup, and rich concurrency/batch primitives out of the box.
    MD
  },
  tags: {
    "background jobs" => 98,
    "PostgreSQL job queue" => 100,
    "cron scheduling" => 92,
    "prevent duplicate jobs" => 88
  }
)

seed_gem!(
  category: categories["background-jobs-scheduling"],
  attrs: {
    name: "solid_queue",
    tagline: "Rails 8 official database-backed Active Job backend supporting Postgres, MySQL, and SQLite.",
    install_command: "bundle add solid_queue",
    latest_version: "1.1.0",
    downloads_count: 11_200_000,
    last_release_at: 1.month.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/solid_queue",
    github_url: "https://github.com/rails/solid_queue",
    official_docs_url: "https://github.com/rails/solid_queue#readme",
    problem_solved: <<~MD,
      New Rails applications historically needed Redis and Sidekiq just to send asynchronous Action Mailers or run background tasks.

      `solid_queue` is the official Rails 8 Active Job backend built on `FOR UPDATE SKIP LOCKED` across PostgreSQL, MySQL, and SQLite—providing concurrency limits, recurring tasks (`config/recurring.yml`), and multi-process supervisor workers with zero extra datastores.
    MD
    quick_start_guide: <<~MD,
      ### 1. Install & Run Workers
      ```bash
      bin/rails solid_queue:install
      bin/jobs # Starts supervisor & worker processes
      ```

      ### 2. Configure Recurring Jobs
      ```yaml
      # config/recurring.yml
      production:
        sync_gems:
          command: "RubyGem.find_each { |g| SyncGemMetadataJob.perform_later(g.id) }"
          schedule: every day at 3am
      ```
    MD
    when_to_use: <<~MD,
      - **Default choice for Rails 8** applications running PostgreSQL, MySQL, or SQLite that want zero-Redis simplicity.
      - Pair with `mission_control-jobs` if you want a web dashboard for inspecting failed jobs.
    MD
    rails_builtin_alternative: <<~MD
      `solid_queue` **is** Rails 8's built-in default queue adapter (installed automatically by `rails new`). Use it unless you need PostgreSQL `LISTEN/NOTIFY` + built-in dashboard (`good_job`) or extreme Redis throughput (`sidekiq`).
    MD
  },
  tags: {
    "background jobs" => 96,
    "Rails 8 default queue" => 100,
    "recurring tasks" => 90,
    "background job retries" => 85
  }
)

# --- Authentication & Authorization ---
seed_gem!(
  category: categories["authentication-authorization"],
  attrs: {
    name: "devise",
    tagline: "Flexible, battle-tested authentication solution for Rails with Warden middleware.",
    install_command: "bundle add devise",
    latest_version: "4.9.4",
    downloads_count: 198_000_000,
    last_release_at: 5.months.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/devise",
    github_url: "https://github.com/heartcombo/devise",
    official_docs_url: "https://github.com/heartcombo/devise#readme",
    problem_solved: <<~MD,
      Building email confirmation, account lockout after failed attempts, password resets, remember-me cookies, and OmniAuth social logins from scratch involves subtle security edge cases.

      `devise` composes 10 modular Warden-backed strategies (`database_authenticatable`, `confirmable`, `lockable`, `trackable`, `omniauthable`) so teams get full authentication workflows in minutes.
    MD
    quick_start_guide: <<~MD,
      ### 1. Generate Initializer & User Model
      ```bash
      bin/rails generate devise:install
      bin/rails generate devise User
      bin/rails db:migrate
      ```

      ### 2. Protect Controllers
      ```ruby
      class DashboardController < ApplicationController
        before_action :authenticate_user!
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `devise`** when you need `confirmable`, `lockable`, `invitable`, or `OmniAuth` integrations out of the box.
      - **Avoid** if you only need simple email/password login + password reset—customizing Devise's Warden internals can feel heavy compared to Rails 8's native authentication generator.
    MD
    rails_builtin_alternative: <<~MD
      Rails 8 includes `bin/rails generate authentication`, which generates clean, readable `User`, `Session`, `SessionsController`, and `PasswordsController` code right into your app. Reach for Rails 8's generator for standard login flows; choose `devise` when you need email confirmation, account lockouts, or ecosystem plugins like `devise_invitable`.
    MD
  },
  tags: {
    "user authentication" => 100,
    "password reset" => 90,
    "email confirmation" => 92,
    "account lockout" => 85
  }
)

seed_gem!(
  category: categories["authentication-authorization"],
  attrs: {
    name: "pundit",
    tagline: "Minimal, idiomatic authorization using plain Ruby policy classes.",
    install_command: "bundle add pundit",
    latest_version: "2.4.0",
    downloads_count: 68_000_000,
    last_release_at: 3.months.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/pundit",
    github_url: "https://github.com/varvet/pundit",
    official_docs_url: "https://github.com/varvet/pundit#readme",
    problem_solved: <<~MD,
      Scattering `if current_user.admin? || @post.user_id == current_user.id` checks across controllers and views quickly becomes untestable and prone to IDOR authorization bypass bugs.

      `pundit` encapsulates authorization rules in plain Ruby classes (`PostPolicy`) with `authorize @post` and `policy_scope(Post)` helpers, plus `verify_authorized` after-actions so no endpoint accidentally skips checks.
    MD
    quick_start_guide: <<~MD,
      ### 1. Define a Policy Class
      ```ruby
      # app/policies/article_policy.rb
      class ArticlePolicy < ApplicationPolicy
        def update?
          user.admin? || record.author_id == user.id
        end

        class Scope < ApplicationPolicy::Scope
          def resolve
            user.admin? ? scope.all : scope.where(published: true)
          end
        end
      end
      ```

      ### 2. Enforce in Controllers
      ```ruby
      def update
        @article = Article.find(params[:id])
        authorize @article
        # ...
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `pundit`** when you want minimal, zero-DSL plain Ruby objects that are effortless to unit test.
      - **Consider `action_policy`** if you need built-in failure reasons (explaining *why* a user was denied), policy caching, or pre-checks.
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in authorization framework (`has_secure_password` and Rails 8 authentication handle *who you are*, not *what you can access*). `pundit` is the lightest idiomatic layer you can add on top.
    MD
  },
  tags: {
    "authorization" => 100,
    "role-based access control" => 95,
    "policy scopes" => 92,
    "multi-tenancy permissions" => 80
  }
)

seed_gem!(
  category: categories["authentication-authorization"],
  attrs: {
    name: "action_policy",
    tagline: "Composable authorization framework with failure reasons, caching, and pre-checks.",
    install_command: "bundle add action_policy",
    latest_version: "0.7.5",
    downloads_count: 5_400_000,
    last_release_at: 2.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/action_policy",
    github_url: "https://github.com/palkan/action_policy",
    official_docs_url: "https://actionpolicy.evilmartians.io/",
    problem_solved: <<~MD,
      As apps grow, teams need more than boolean `true/false` permissions—they need to tell the UI *why* a button is disabled (e.g., `"Upgrade to Pro to invite teammates"`), cache expensive permission lookups, and reuse policies in Action Cable or GraphQL.

      `action_policy` provides a Pundit-inspired API enhanced with `reasons` tracking, `pre_check` hooks, and built-in memoization/cache backends.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # app/policies/project_policy.rb
      class ProjectPolicy < ApplicationPolicy
        pre_check :allow_admins

        def destroy?
          check?(:owner?) && !record.archived?
        end

        private

        def allow_admins
          allow! if user.admin?
        end

        def owner?
          record.owner_id == user.id
        end
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Choose `action_policy`** for complex SaaS permissions, GraphQL APIs, or UIs that display detailed denial reasons.
      - **Choose `pundit`** for simpler CRUD apps where minimal footprint matters most.
    MD
    rails_builtin_alternative: <<~MD
      Rails provides no native policy or RBAC framework; `action_policy` integrates deeply with Rails controllers, Active Support caching, and Action Cable channels.
    MD
  },
  tags: {
    "authorization" => 96,
    "policy caching" => 95,
    "role-based access control" => 90,
    "GraphQL authorization" => 85
  }
)

# --- Search & Filtering ---
seed_gem!(
  category: categories["search-filtering"],
  attrs: {
    name: "pg_search",
    tagline: "PostgreSQL full-text search, trigram similarity, and multi-model search scopes.",
    install_command: "bundle add pg_search",
    latest_version: "2.3.7",
    downloads_count: 26_100_000,
    last_release_at: 4.months.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/pg_search",
    github_url: "https://github.com/Casecommons/pg_search",
    official_docs_url: "https://github.com/Casecommons/pg_search#readme",
    problem_solved: <<~MD,
      Using `LIKE '%term%'` queries does full table scans and misses stemmed words, typos, and relevance weighting. Spinning up Elasticsearch or Algolia just to search 50,000 rows adds huge cost and sync bugs.

      `pg_search` gives you clean ActiveRecord scopes (`pg_search_scope`) powered by PostgreSQL's `tsvector` full-text search, `pg_trgm` trigram similarity, and `multisearch` across multiple models.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      class Product < ApplicationRecord
        include PgSearch::Model

        pg_search_scope :search_catalog,
          against: { name: "A", summary: "B", description: "C" },
          associated_against: { tags: :name },
          using: {
            tsearch: { prefix: true, dictionary: "english" },
            trigram: { threshold: 0.25 }
          }
      end

      Product.search_catalog("wireless keyboard")
      ```
    MD
    when_to_use: <<~MD,
      - **Use `pg_search`** when your data already lives in PostgreSQL and you want weighted full-text + typo-tolerant search without managing an external search cluster.
      - **Upgrade to `meilisearch-rails`** if you need faceted e-commerce filtering, instant typo tolerance at >1M docs, or synonym dictionaries.
    MD
    rails_builtin_alternative: <<~MD
      ActiveRecord lets you declare raw `t.tsvector` columns, GIN indexes, and `websearch_to_tsquery` SQL directly (just as Find Gems itself does!). `pg_search` wraps that SQL boilerplate into ergonomic ActiveRecord scopes and handles `multisearch` across models.
    MD
  },
  tags: {
    "full-text search" => 100,
    "PostgreSQL search" => 98,
    "fuzzy matching" => 90,
    "weighted search ranking" => 88
  }
)

seed_gem!(
  category: categories["search-filtering"],
  attrs: {
    name: "ransack",
    tagline: "Object-based multi-field filtering and column sorting for Rails forms and APIs.",
    install_command: "bundle add ransack",
    latest_version: "4.2.1",
    downloads_count: 58_400_000,
    last_release_at: 2.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/ransack",
    github_url: "https://github.com/activerecord-hackery/ransack",
    official_docs_url: "https://activerecord-hackery.github.io/ransack/",
    problem_solved: <<~MD,
      Admin panels and B2B data tables routinely need dozens of filter predicates (`created_at >=`, `status IN`, `email CONTAINS`, `total BETWEEN`) plus sortable table headers—writing manual `if params[:...].present?` chains for every filter explodes in boilerplate.

      `ransack` binds form inputs directly to safe ActiveRecord predicate queries (`name_cont`, `price_gteq`, `status_in`) and provides `sort_link` view helpers.
    MD
    quick_start_guide: <<~MD,
      ### 1. Allowlist Searchable Attributes (Required in Ransack 4+)
      ```ruby
      class Order < ApplicationRecord
        def self.ransackable_attributes(_auth_object = nil)
          %w[status total_cents created_at]
        end

        def self.ransackable_associations(_auth_object = nil)
          %w[customer]
        end
      end
      ```

      ### 2. Query in Controller
      ```ruby
      @q = Order.ransack(params[:q])
      @orders = @q.result(distinct: true).includes(:customer)
      ```
    MD
    when_to_use: <<~MD,
      - **Use `ransack`** for structured multi-column admin filters, date range pickers, and sortable tables.
      - **Never** expose Ransack to untrusted public queries without strict `ransackable_attributes` / `ransackable_associations` allowlists (Ransack 4 enforces this by default).
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in query-predicate builder for filter forms; teams either write custom Form/Filter objects with ActiveRecord scopes or adopt `ransack`.
    MD
  },
  tags: {
    "dynamic filtering" => 100,
    "table sorting" => 94,
    "admin search" => 90,
    "query builder" => 85
  }
)

seed_gem!(
  category: categories["search-filtering"],
  attrs: {
    name: "meilisearch-rails",
    tagline: "Sub-50ms typo-tolerant, faceted instant search engine integration for Rails.",
    install_command: "bundle add meilisearch-rails",
    latest_version: "0.14.0",
    downloads_count: 1_450_000,
    last_release_at: 2.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/meilisearch-rails",
    github_url: "https://github.com/meilisearch/meilisearch-rails",
    official_docs_url: "https://www.meilisearch.com/docs/learn/getting_started/ruby_on_rails",
    problem_solved: <<~MD,
      Consumer marketplaces, documentation sites, and SaaS catalogs often demand sub-50ms search-as-you-type with aggressive typo tolerance (`"rubi on ralis"` -> `"Ruby on Rails"`), synonym rules, and dynamic facet counts.

      `meilisearch-rails` syncs ActiveRecord models into a lightweight Meilisearch engine (either self-hosted binary or cloud) via Active Job callbacks.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      class Package < ApplicationRecord
        include MeiliSearch::Rails

        meilisearch enqueue: true do
          attribute :name, :tagline, :category_name
          searchable_attributes %i[name tagline]
          filterable_attributes %i[category_name maintenance_status]
        end
      end

      Package.search("pdf export", filter: "maintenance_status = 'active'")
      ```
    MD
    when_to_use: <<~MD,
      - **Use `meilisearch-rails`** when search UX (typo tolerance, faceted counts, highlighting, synonyms) is a core product differentiator.
      - **Stick with PostgreSQL + `pg_search`** if you want zero extra infrastructure and ACID-consistent search results.
    MD
    rails_builtin_alternative: <<~MD
      PostgreSQL full-text search + `pg_trgm` handles 80% of Rails search needs inside your existing DB. `meilisearch-rails` is worth adding once you need dedicated faceted search and sub-50ms typo-tolerant ranking at scale.
    MD
  },
  tags: {
    "typo-tolerant search" => 100,
    "faceted search" => 96,
    "instant search" => 92,
    "full-text search" => 85
  }
)

# --- API, HTTP & Rate Limiting ---
seed_gem!(
  category: categories["api-http-rate-limiting"],
  attrs: {
    name: "rack-attack",
    tagline: "Rack middleware for blocking, throttling, and safelisting abusive HTTP traffic.",
    install_command: "bundle add rack-attack",
    latest_version: "6.7.0",
    downloads_count: 89_500_000,
    last_release_at: 3.months.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/rack-attack",
    github_url: "https://github.com/rack/rack-attack",
    official_docs_url: "https://github.com/rack/rack-attack#readme",
    problem_solved: <<~MD,
      Public login endpoints, password reset forms, and REST APIs are constant targets for credential stuffing, scraping, and accidental client retry storms that can overwhelm Puma workers and database connections.

      `rack-attack` runs early in the Rack middleware stack—before Rails routing or database work—to throttle IPs, rate-limit API keys, block known bad paths (e.g., `/wp-login.php`), and emit `429 Too Many Requests` with `Retry-After` headers.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # config/initializers/rack_attack.rb
      class Rack::Attack
        # Throttle all requests by IP (300 req / 5 min)
        throttle("req/ip", limit: 300, period: 5.minutes) { |req| req.ip }

        # Tighter limit on login attempts by email
        throttle("logins/email", limit: 5, period: 20.seconds) do |req|
          if req.path == "/session" && req.post?
            req.params["email_address"].to_s.downcase.strip.presence
          end
        end
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `rack-attack`** for app-wide IP throttling, Fail2Ban-style scanning blocks, and API token rate limits across all endpoints before hitting Rails controllers.
      - Back `Rack::Attack.cache.store` with Redis or Solid Cache in multi-server production.
    MD
    rails_builtin_alternative: <<~MD
      Rails 7.2 / 8.0 introduced controller-level `rate_limit to: 10, within: 3.minutes` (as used in Rails 8's generated `SessionsController`). Use `rate_limit` for simple per-controller action limits; use `rack-attack` when you need Rack-level IP blocking, Fail2Ban rules, or global API throttling before routing.
    MD
  },
  tags: {
    "rate limiting" => 100,
    "DDoS protection" => 92,
    "brute-force protection" => 95,
    "API throttling" => 94
  }
)

seed_gem!(
  category: categories["api-http-rate-limiting"],
  attrs: {
    name: "faraday",
    tagline: "Composable Ruby HTTP client with middleware for retries, logging, and JSON parsing.",
    install_command: "bundle add faraday faraday-retry",
    latest_version: "2.12.2",
    downloads_count: 410_000_000,
    last_release_at: 3.weeks.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/faraday",
    github_url: "https://github.com/lostisland/faraday",
    official_docs_url: "https://lostisland.github.io/faraday/",
    problem_solved: <<~MD,
      Calling external APIs with raw `Net::HTTP` requires verbose boilerplate for timeouts, JSON serialization, bearer headers, structured logging, and exponential backoff retries on transient `502`/`503` failures.

      `faraday` wraps adapters (`Net::HTTP`, `Typhoeus`, `HTTPX`) behind a clean Rack-like middleware pipeline so API clients stay modular, testable, and resilient.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      client = Faraday.new(url: "https://api.example.com") do |f|
        f.request :json
        f.request :retry, max: 3, interval: 0.5, backoff_factor: 2
        f.response :json
        f.response :raise_error
        f.options.timeout = 5
        f.options.open_timeout = 2
      end

      response = client.get("/v1/invoices", { status: "paid" })
      response.body # Parsed Hash
      ```
    MD
    when_to_use: <<~MD,
      - **Use `faraday`** for building clean third-party API client wrappers with centralized retry, auth, and instrumentation middleware.
      - Always configure explicit `timeout` and `open_timeout` to avoid hanging Puma threads.
    MD
    rails_builtin_alternative: <<~MD
      Ruby's stdlib `Net::HTTP` ships with zero dependencies and works great for simple single-endpoint calls (such as `RubygemsSyncService` in this app!). Reach for `faraday` when you build full SDK clients needing retry middleware, JSON handling, and swappable HTTP adapters.
    MD
  },
  tags: {
    "HTTP client" => 100,
    "API integration" => 95,
    "automatic retries" => 90,
    "timeouts & resilience" => 85
  }
)

seed_gem!(
  category: categories["api-http-rate-limiting"],
  attrs: {
    name: "blueprinter",
    tagline: "Fast, declarative JSON serializer with view presets and zero N+1 surprises.",
    install_command: "bundle add blueprinter",
    latest_version: "1.2.1",
    downloads_count: 24_600_000,
    last_release_at: 3.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/blueprinter",
    github_url: "https://github.com/procore-oss/blueprinter",
    official_docs_url: "https://github.com/procore-oss/blueprinter#readme",
    problem_solved: <<~MD,
      Rendering complex JSON responses via `as_json` leaks internal database columns, while ERB-based templates like Jbuilder can be slow on large collections and hard to share across API endpoints.

      `blueprinter` defines explicit, fast Ruby serializer classes (`Blueprint`) with named `view` presets (`:summary`, `:extended`) and pluggable JSON engines like `Oj`.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # app/blueprints/ruby_gem_blueprint.rb
      class RubyGemBlueprint < Blueprinter::Base
        identifier :id
        fields :name, :tagline, :latest_version

        view :extended do
          fields :downloads_count, :github_url
          association :category, blueprint: CategoryBlueprint
        end
      end

      # Controller:
      render json: RubyGemBlueprint.render(@ruby_gems, view: :extended)
      ```
    MD
    when_to_use: <<~MD,
      - **Use `blueprinter`** for REST JSON APIs needing predictable schemas, multiple view levels, and high serialization throughput.
      - Consider `alba` if you want an even newer ultra-fast serializer with Dry-style type support.
    MD
    rails_builtin_alternative: <<~MD
      Rails includes `jbuilder` in default `Gemfile`s and `ActiveModel::Serialization` (`as_json`). `blueprinter` is significantly faster than Jbuilder on large arrays and enforces cleaner API contracts than `as_json`.
    MD
  },
  tags: {
    "JSON serialization" => 100,
    "REST API responses" => 95,
    "API versioning & views" => 88,
    "serializer performance" => 85
  }
)

# --- File Uploads & PDF Generation ---
seed_gem!(
  category: categories["file-uploads-pdf-generation"],
  attrs: {
    name: "shrine",
    tagline: "Modular file attachment toolkit with direct S3 uploads, backgrounding, and derivatives.",
    install_command: "bundle add shrine",
    latest_version: "3.6.0",
    downloads_count: 19_400_000,
    last_release_at: 4.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/shrine",
    github_url: "https://github.com/shrinerb/shrine",
    official_docs_url: "https://shrinerb.com/",
    problem_solved: <<~MD,
      Proxying large video or document uploads through Rails Puma workers ties up threads and hits request timeouts. Teams also need deterministic file metadata, virus scanning hooks, and pre-generated image thumbnails.

      `shrine` uses a clean plugin architecture supporting direct presigned uploads to S3/GCS, streaming downloads, background promotion/deletion, and eager `derivatives` processing.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # app/uploaders/document_uploader.rb
      class DocumentUploader < Shrine
        plugin :validation_helpers
        plugin :derivatives

        Attacher.validate do
          validate_max_size 20 * 1024 * 1024
          validate_mime_type %w[application/pdf image/png image/jpeg]
        end
      end

      class Invoice < ApplicationRecord
        include DocumentUploader::Attachment(:pdf)
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `shrine`** when you need fine-grained control over S3 prefixes/keys, custom upload validations, non-ActiveRecord models, or eager multi-derivative pipelines.
      - **Use Rails Active Storage** for standard attachments where deep Rails integration and minimal setup are top priority.
    MD
    rails_builtin_alternative: <<~MD
      Rails ships **Active Storage** (`has_one_attached`, `has_many_attached`) with direct-to-cloud uploads and on-demand image variants. Active Storage is the best default for most apps; `shrine` shines when you need custom S3 key structures, eager derivative storage, or zero Active Storage table coupling.
    MD
  },
  tags: {
    "file uploads" => 100,
    "direct S3 upload" => 95,
    "image derivatives" => 90,
    "file validation" => 85
  }
)

seed_gem!(
  category: categories["file-uploads-pdf-generation"],
  attrs: {
    name: "wicked_pdf",
    tagline: "Generate PDFs directly from Rails HTML/ERB views using wkhtmltopdf.",
    install_command: "bundle add wicked_pdf",
    latest_version: "2.8.0",
    downloads_count: 34_200_000,
    last_release_at: 8.months.ago,
    maintenance_status: :maintenance_mode,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/wicked_pdf",
    github_url: "https://github.com/mileszs/wicked_pdf",
    official_docs_url: "https://github.com/mileszs/wicked_pdf#readme",
    problem_solved: <<~MD,
      Programmatic PDF libraries like `prawn` require hand-calculating X/Y coordinates, fonts, and page breaks in Ruby—making styled invoices or reports painful to maintain.

      `wicked_pdf` lets you reuse standard Rails ERB templates and CSS to render PDFs via the `wkhtmltopdf` binary.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      class InvoicesController < ApplicationController
        def show
          @invoice = Invoice.find(params[:id])
          respond_to do |format|
            format.html
            format.pdf do
              render pdf: "invoice-\#{@invoice.number}",
                     template: "invoices/show",
                     layout: "pdf"
            end
          end
        end
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Maintain existing apps** already using `wicked_pdf` + `wkhtmltopdf`.
      - **For new projects**, prefer **`ferrum`** (headless Chrome) or **`grover`** because `wkhtmltopdf` is archived upstream and lacks modern CSS Grid/Flexbox support!
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in HTML-to-PDF renderer. Today, headless Chromium via `ferrum` or `grover` is generally recommended over `wicked_pdf` for modern Tailwind/CSS layouts.
    MD
  },
  tags: {
    "PDF generation" => 90,
    "PDF export" => 90,
    "HTML to PDF" => 88,
    "invoice generation" => 85
  }
)

seed_gem!(
  category: categories["file-uploads-pdf-generation"],
  attrs: {
    name: "ferrum",
    tagline: "Pure-Ruby Chrome DevTools driver for modern HTML-to-PDF export, screenshots, and scraping.",
    install_command: "bundle add ferrum",
    latest_version: "0.17.1",
    downloads_count: 11_800_000,
    last_release_at: 1.month.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/ferrum",
    github_url: "https://github.com/rubycdp/ferrum",
    official_docs_url: "https://github.com/rubycdp/ferrum#readme",
    problem_solved: <<~MD,
      Legacy HTML-to-PDF tools (`wkhtmltopdf`) fail on Tailwind CSS, CSS Grid, Flexbox, and modern JavaScript charts. Meanwhile, Node-based Puppeteer wrappers force you to maintain a Node runtime in production containers.

      `ferrum` communicates directly with headless Chrome/Chromium over WebSockets using pure Ruby—giving you pixel-perfect Tailwind PDFs, screenshots, and JS-rendered page automation with zero Node.js dependency.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # Render a Rails ERB view to PDF using headless Chrome
      html = ApplicationController.render(
        template: "invoices/pdf",
        assigns: { invoice: @invoice }
      )

      browser = Ferrum::Browser.new(headless: true, timeout: 15)
      page = browser.create_page
      page.content = html
      pdf_bytes = page.pdf(format: :A4, print_background: true)
      browser.quit
      ```
    MD
    when_to_use: <<~MD,
      - **Top choice for new Rails apps** generating PDFs from Tailwind CSS / modern HTML or capturing dynamic screenshots.
      - Run PDF rendering inside a background job (`Solid Queue` / `Sidekiq`) and reuse/pool browser instances for high volume.
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in PDF generator. Combining `ApplicationController.render` with `ferrum` (or `grover`) is the cleanest modern Rails 8 pattern for pixel-perfect PDFs.
    MD
  },
  tags: {
    "PDF generation" => 100,
    "PDF export" => 98,
    "HTML to PDF" => 96,
    "headless browser screenshots" => 92
  }
)

# --- Payments & Billing ---
seed_gem!(
  category: categories["payments-billing"],
  attrs: {
    name: "pay",
    tagline: "Unified Rails payments & subscriptions engine for Stripe, Paddle, Braintree, and Lemon Squeezy.",
    install_command: "bundle add pay",
    latest_version: "10.0.0",
    downloads_count: 2_800_000,
    last_release_at: 1.month.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/pay",
    github_url: "https://github.com/pay-rails/pay",
    official_docs_url: "https://github.com/pay-rails/pay#readme",
    problem_solved: <<~MD,
      Wiring up a payment gateway manually with raw SDKs requires building database tables for customers, payment methods, subscriptions, invoices, and idempotent webhook handlers from scratch.

      `pay` mounts directly into your Rails models (`pay_customer`), syncing Stripe, Paddle, Braintree, and Lemon Squeezy subscriptions, checkout sessions, and webhooks cleanly into ActiveRecord.
    MD
    quick_start_guide: <<~MD,
      ```bash
      bin/rails pay:install:migrations
      bin/rails db:migrate
      ```
      ```ruby
      class User < ApplicationRecord
        pay_customer
      end

      user.set_payment_processor :stripe
      checkout = user.payment_processor.checkout(mode: "subscription", line_items: "price_123")
      redirect_to checkout.url, allow_other_host: true
      ```
    MD
    when_to_use: <<~MD,
      - **Best Rails-native choice** for SaaS subscriptions, customer billing portals, and multi-gateway checkout (`Stripe`, `Paddle`, `Braintree`, `Lemon Squeezy`).
      - **Choose raw `stripe`** if you have a bespoke marketplace/Connect architecture that doesn't map to Pay's subscription schema.
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in payment gateway or billing abstraction. `pay` is the standard Rails community engine sitting on top of official payment gateway SDKs.
    MD
  },
  tags: {
    "payment gateway" => 100,
    "Stripe subscriptions" => 98,
    "SaaS billing" => 96,
    "payment webhooks" => 90
  }
)

seed_gem!(
  category: categories["payments-billing"],
  attrs: {
    name: "stripe",
    tagline: "Official Stripe Ruby SDK for payments, Checkout, Connect marketplaces, and webhooks.",
    install_command: "bundle add stripe",
    latest_version: "13.0.0",
    downloads_count: 95_000_000,
    last_release_at: 2.weeks.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/stripe",
    github_url: "https://github.com/stripe/stripe-ruby",
    official_docs_url: "https://docs.stripe.com/api?lang=ruby",
    problem_solved: <<~MD,
      Accepting global credit cards, Apple Pay, SEPA, and marketplace payouts safely requires PCI-compliant tokenization, idempotency keys, and cryptographic webhook signature verification.

      `stripe` is the official Ruby client maintained by Stripe for PaymentIntents, Checkout Sessions, Stripe Connect, Billing, and `Stripe::Webhook.construct_event`.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # config/initializers/stripe.rb
      Stripe.api_key = ENV.fetch("STRIPE_SECRET_KEY")

      session = Stripe::Checkout::Session.create(
        mode: "payment",
        line_items: [{ price: "price_123", quantity: 1 }],
        success_url: checkout_success_url,
        cancel_url: pricing_url
      )
      ```
    MD
    when_to_use: <<~MD,
      - **Use `stripe` directly** for one-off Checkout payments, Stripe Connect multi-party payouts, or full API control.
      - **Pair with `pay`** if you want prebuilt ActiveRecord subscription tables and webhook syncing.
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in payment processing SDK; `stripe` is the canonical direct dependency for Stripe payment gateway integrations.
    MD
  },
  tags: {
    "payment gateway" => 98,
    "Stripe API" => 100,
    "checkout payments" => 95,
    "marketplace payouts" => 88
  }
)

seed_gem!(
  category: categories["payments-billing"],
  attrs: {
    name: "activemerchant",
    tagline: "Unified Ruby payment gateway abstraction supporting dozens of global merchant processors.",
    install_command: "bundle add activemerchant",
    latest_version: "1.140.0",
    downloads_count: 38_000_000,
    last_release_at: 2.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/activemerchant",
    github_url: "https://github.com/activemerchant/active_merchant",
    official_docs_url: "https://github.com/activemerchant/active_merchant#readme",
    problem_solved: <<~MD,
      Enterprise e-commerce platforms and regional merchants often must integrate legacy or country-specific payment gateways (Authorize.Net, CyberSource, Adyen, Payflow, Worldpay) behind one consistent API.

      Extracted from Shopify, `activemerchant` provides a unified `authorize`, `capture`, `purchase`, and `refund` interface across dozens of payment gateways.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      gateway = ActiveMerchant::Billing::StripeGateway.new(login: ENV["STRIPE_SECRET_KEY"])
      response = gateway.purchase(1999, credit_card, currency: "USD")

      if response.success?
        order.mark_paid!(response.authorization)
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `activemerchant`** when your app must support multiple regional or legacy merchant gateways through a single Ruby interface.
      - **Prefer `pay` or `stripe`** if you only use Stripe/Paddle and want modern Checkout + SCA/3DS flows.
    MD
    rails_builtin_alternative: <<~MD
      Rails has no built-in payment gateway adapter; `activemerchant` remains the classic multi-gateway abstraction in Ruby.
    MD
  },
  tags: {
    "payment gateway" => 99,
    "multi-gateway payments" => 96,
    "credit card processing" => 92,
    "merchant billing" => 88
  }
)

seed_gem!(
  category: categories["payments-billing"],
  attrs: {
    name: "money-rails",
    tagline: "Integer-cents Money value objects and multi-currency helpers for ActiveRecord.",
    install_command: "bundle add money-rails",
    latest_version: "1.15.0",
    downloads_count: 29_000_000,
    last_release_at: 3.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/money-rails",
    github_url: "https://github.com/RubyMoney/money-rails",
    official_docs_url: "https://github.com/RubyMoney/money-rails#readme",
    problem_solved: <<~MD,
      Storing prices as floats causes subtle IEEE-754 rounding bugs (`0.1 + 0.2 != 0.3`), and mixing USD, EUR, or JPY (zero-decimal currency!) breaks naive `/ 100.0` formatting.

      `money-rails` integrates the `Money` gem into ActiveRecord with `monetize :price_cents`, accurate currency-aware formatting, and safe exchange math.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      class Product < ApplicationRecord
        monetize :price_cents
      end

      product = Product.new(price: Money.from_amount(29.99, "USD"))
      product.price.format # => "$29.99"
      ```
    MD
    when_to_use: <<~MD,
      - **Use `money-rails`** on every billing, invoice, or e-commerce Rails app dealing with currency formatting or multi-currency arithmetic.
    MD
    rails_builtin_alternative: <<~MD
      Rails has `number_to_currency` for display and SQL `decimal` columns, but no currency-safe `Money` value object that prevents adding USD to EUR by mistake.
    MD
  },
  tags: {
    "currency handling" => 100,
    "payment math" => 92,
    "multi-currency pricing" => 94,
    "billing & invoicing" => 88
  }
)

# --- Pagination, Testing & Dev Tools ---
seed_gem!(
  category: categories["pagination-testing-dev-tools"],
  attrs: {
    name: "pagy",
    tagline: "Fastest, lowest-memory agnostic pagination gem for Rails and Ruby.",
    install_command: "bundle add pagy",
    latest_version: "9.3.0",
    downloads_count: 49_000_000,
    last_release_at: 2.weeks.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/pagy",
    github_url: "https://github.com/ddnexus/pagy",
    official_docs_url: "https://ddnexus.github.io/pagy/",
    problem_solved: <<~MD,
      Older pagination gems monkey-patch ActiveRecord relations and allocate dozens of objects per page link, adding noticeable GC pressure on busy index endpoints.

      `pagy` uses pure, zero-monkey-patch Ruby and minimal allocations—rendering pagination metadata and links up to 40x faster than legacy alternatives, with built-in Turbo/keyset/overflow extras.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      # app/controllers/application_controller.rb
      include Pagy::Backend

      # app/controllers/posts_controller.rb
      def index
        @pagy, @posts = pagy(Post.order(created_at: :desc), limit: 25)
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Default pagination choice** for modern Rails 7/8 apps, Turbo Frames, and JSON APIs.
    MD
    rails_builtin_alternative: <<~MD
      Rails does not ship a built-in pagination helper (`limit`/`offset` only). `pagy` is the lightest, fastest drop-in solution.
    MD
  },
  tags: {
    "pagination" => 100,
    "infinite scroll" => 90,
    "keyset pagination" => 92,
    "low memory performance" => 85
  }
)

seed_gem!(
  category: categories["pagination-testing-dev-tools"],
  attrs: {
    name: "rspec-rails",
    tagline: "Expressive behavior-driven testing framework for Rails models, requests, and system specs.",
    install_command: "bundle add rspec-rails --group development,test",
    latest_version: "7.1.0",
    downloads_count: 185_000_000,
    last_release_at: 1.month.ago,
    maintenance_status: :active,
    featured: true,
    rubygems_url: "https://rubygems.org/gems/rspec-rails",
    github_url: "https://github.com/rspec/rspec-rails",
    official_docs_url: "https://rspec.info/",
    problem_solved: <<~MD,
      Teams wanting expressive `describe` / `context` / `it` test organization, composable matchers, and built-in mocking/stubbing often prefer RSpec's DSL over Minitest assertions.
    MD
    quick_start_guide: <<~MD,
      ```bash
      bin/rails generate rspec:install
      bundle exec rspec
      ```
    MD
    when_to_use: <<~MD,
      - **Use `rspec-rails`** if your team prefers BDD specs, shared contexts, and `rspec-mocks`.
      - **Stick with Rails' built-in Minitest** if you prefer faster boot times and standard Ruby syntax.
    MD
    rails_builtin_alternative: <<~MD
      Rails ships **Minitest** out of the box (`bin/rails test`) with parallel test execution, fixtures, and ActionDispatch integration tests.
    MD
  },
  tags: {
    "automated testing" => 100,
    "BDD specs" => 96,
    "request specs" => 90,
    "test mocking" => 88
  }
)

seed_gem!(
  category: categories["pagination-testing-dev-tools"],
  attrs: {
    name: "factory_bot_rails",
    tagline: "Maintainable, composable test data factories replacing static YAML fixtures.",
    install_command: "bundle add factory_bot_rails --group development,test",
    latest_version: "6.4.4",
    downloads_count: 162_000_000,
    last_release_at: 3.months.ago,
    maintenance_status: :active,
    featured: false,
    rubygems_url: "https://rubygems.org/gems/factory_bot_rails",
    github_url: "https://github.com/thoughtbot/factory_bot_rails",
    official_docs_url: "https://github.com/thoughtbot/factory_bot/blob/main/GETTING_STARTED.md",
    problem_solved: <<~MD,
      Global YAML fixtures become brittle in large apps where tests mutate shared rows or need valid complex object graphs with traits and sequences.

      `factory_bot_rails` defines clean Ruby factories (`create(:user, :admin)`) with `build`, `build_stubbed`, traits, and automatic sequences.
    MD
    quick_start_guide: <<~MD,
      ```ruby
      FactoryBot.define do
        factory :user do
          sequence(:email_address) { |n| "dev\#{n}@example.com" }
          password { "password123" }

          trait :admin do
            admin { true }
          end
        end
      end
      ```
    MD
    when_to_use: <<~MD,
      - **Use `factory_bot_rails`** when object graphs vary heavily per test; prefer `build_stubbed` where DB writes aren't needed.
    MD
    rails_builtin_alternative: <<~MD
      Rails ships YAML **fixtures** (`test/fixtures/*.yml`) which load once per suite and run significantly faster than `FactoryBot.create` on large suites.
    MD
  },
  tags: {
    "test data factories" => 100,
    "automated testing" => 92,
    "test fixtures alternative" => 90
  }
)

unless ENV["SKIP_RUBYGEMS_SYNC"] == "1" || Rails.env.test?
  puts "Syncing live metadata from RubyGems.org..."
  RubyGem.order(:name).find_each do |gem_record|
    result = RubygemsSyncService.new(gem_record).call
    if result.success?
      puts "  [LIVE] #{gem_record.name} -> v#{gem_record.latest_version} (#{gem_record.downloads_count} downloads)"
    else
      puts "  [WARN] #{gem_record.name}: #{result.error} (kept fallback metadata)"
    end
  end
end

puts "Seeded #{Category.count} categories, #{RubyGem.count} RubyGems, #{FeatureTag.count} feature tags."
