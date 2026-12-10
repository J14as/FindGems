class EnablePgTrgmAndAddAdminToUsers < ActiveRecord::Migration[8.1]
  def change
    enable_extension "pg_trgm" unless extension_enabled?("pg_trgm")

    add_column :users, :admin, :boolean, default: false, null: false
  end
end
