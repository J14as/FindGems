class CreateRubyGems < ActiveRecord::Migration[8.1]
  def change
    create_table :ruby_gems do |t|
      t.references :category, null: false, foreign_key: true
      t.string :name, null: false
      t.string :slug, null: false
      t.string :tagline, null: false
      t.text :problem_solved, null: false
      t.string :install_command
      t.text :quick_start_guide
      t.text :when_to_use
      t.text :rails_builtin_alternative
      t.string :official_docs_url
      t.string :github_url
      t.string :rubygems_url
      t.string :latest_version
      t.bigint :downloads_count, default: 0, null: false
      t.integer :stars_count, default: 0, null: false
      t.datetime :last_release_at
      t.integer :maintenance_status, default: 0, null: false
      t.boolean :featured, default: false, null: false
      t.tsvector :search_vector

      t.timestamps
    end

    add_index :ruby_gems, :name, unique: true
    add_index :ruby_gems, :slug, unique: true
    add_index :ruby_gems, :featured
    add_index :ruby_gems, :maintenance_status
    add_index :ruby_gems, :downloads_count
    add_index :ruby_gems, :search_vector, using: :gin
    add_index :ruby_gems, :name, using: :gin, opclass: :gin_trgm_ops, name: "index_ruby_gems_on_name_trgm"
    add_index :ruby_gems, :tagline, using: :gin, opclass: :gin_trgm_ops, name: "index_ruby_gems_on_tagline_trgm"
    add_index :ruby_gems, :problem_solved, using: :gin, opclass: :gin_trgm_ops, name: "index_ruby_gems_on_problem_solved_trgm"
  end
end
