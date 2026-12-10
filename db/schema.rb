# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_09_194504) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

  create_table "categories", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.text "description"
    t.string "icon", default: "cube", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_categories_on_name", unique: true
    t.index ["slug"], name: "index_categories_on_slug", unique: true
  end

  create_table "feature_tags", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_feature_tags_on_name", unique: true
    t.index ["name"], name: "index_feature_tags_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["slug"], name: "index_feature_tags_on_slug", unique: true
  end

  create_table "gem_features", force: :cascade do |t|
    t.bigint "ruby_gem_id", null: false
    t.bigint "feature_tag_id", null: false
    t.integer "relevance_score", default: 10, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_tag_id"], name: "index_gem_features_on_feature_tag_id"
    t.index ["relevance_score"], name: "index_gem_features_on_relevance_score"
    t.index ["ruby_gem_id", "feature_tag_id"], name: "index_gem_features_on_ruby_gem_id_and_feature_tag_id", unique: true
    t.index ["ruby_gem_id"], name: "index_gem_features_on_ruby_gem_id"
  end

  create_table "ruby_gems", force: :cascade do |t|
    t.bigint "category_id", null: false
    t.string "name", null: false
    t.string "slug", null: false
    t.string "tagline", null: false
    t.text "problem_solved", null: false
    t.string "install_command"
    t.text "quick_start_guide"
    t.text "when_to_use"
    t.text "rails_builtin_alternative"
    t.string "official_docs_url"
    t.string "github_url"
    t.string "rubygems_url"
    t.string "latest_version"
    t.bigint "downloads_count", default: 0, null: false
    t.integer "stars_count", default: 0, null: false
    t.datetime "last_release_at"
    t.integer "maintenance_status", default: 0, null: false
    t.boolean "featured", default: false, null: false
    t.tsvector "search_vector"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_ruby_gems_on_category_id"
    t.index ["downloads_count"], name: "index_ruby_gems_on_downloads_count"
    t.index ["featured"], name: "index_ruby_gems_on_featured"
    t.index ["maintenance_status"], name: "index_ruby_gems_on_maintenance_status"
    t.index ["name"], name: "index_ruby_gems_on_name", unique: true
    t.index ["name"], name: "index_ruby_gems_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["problem_solved"], name: "index_ruby_gems_on_problem_solved_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["search_vector"], name: "index_ruby_gems_on_search_vector", using: :gin
    t.index ["slug"], name: "index_ruby_gems_on_slug", unique: true
    t.index ["tagline"], name: "index_ruby_gems_on_tagline_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "admin", default: false, null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "gem_features", "feature_tags"
  add_foreign_key "gem_features", "ruby_gems"
  add_foreign_key "ruby_gems", "categories"
  add_foreign_key "sessions", "users"
end
