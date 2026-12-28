use anyhow::Result;
use sea_orm::entity::prelude::*;
use sea_orm::Set;
use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, DeriveEntityModel, Serialize, Deserialize)]
#[sea_orm(table_name = "property")]
pub struct Model {
    #[sea_orm(primary_key, auto_increment = false)]
    pub key: String,
    pub value: String,
}

#[derive(Copy, Clone, Debug, EnumIter, DeriveRelation)]
pub enum Relation {}

impl ActiveModelBehavior for ActiveModel {}

pub(super) mod migrations {

    pub(crate) mod m000001_create_table_properties {
        use sea_orm::{ConnectionTrait, Schema};
        use sea_orm_migration::{MigrationName, MigrationTrait, SchemaManager};

        pub struct Migration;

        impl MigrationName for Migration {
            fn name(&self) -> &str {
                "m000001_create_table_properties"
            }
        }

        #[async_trait::async_trait]
        impl MigrationTrait for Migration {
            async fn up(
                &self,
                manager: &SchemaManager,
            ) -> std::result::Result<(), sea_orm_migration::DbErr> {
                let db = manager.get_connection();
                let backend = db.get_database_backend();
                let schema = Schema::new(backend);
                manager
                    .create_table(
                        schema
                            .create_table_from_entity(super::super::Entity)
                            .if_not_exists()
                            .to_owned(),
                    )
                    .await?;
                Ok(())
            }

            async fn down(
                &self,
                _manager: &SchemaManager,
            ) -> std::result::Result<(), sea_orm_migration::DbErr> {
                Ok(())
            }
        }
    }
}

impl Entity {
    /// 获取属性值
    pub async fn get_value(key: &str) -> Result<Option<String>> {
        let db = super::get_connect().await;
        let record = Entity::find_by_id(key).one(&*db).await?;
        Ok(record.map(|m| m.value))
    }

    /// 设置属性值
    pub async fn set_value(key: String, value: String) -> Result<()> {
        let db = super::get_connect().await;
        // A paper preset is one write through the existing property bridge.
        // Keep the two legacy keys for individual edits and snapshot exports.
        let keys = match key.as_str() {
            "reader_light_paper_pair" => {
                Some(["reader_light_background_color", "reader_light_text_color"])
            }
            "reader_dark_paper_pair" => {
                Some(["reader_dark_background_color", "reader_dark_text_color"])
            }
            _ => None,
        };
        if let Some(keys) = keys {
            return save_paper(&*db, keys, &value).await;
        }
        let model = ActiveModel {
            key: Set(key),
            value: Set(value),
        };
        Entity::insert(model)
            .on_conflict(
                sea_orm::sea_query::OnConflict::column(Column::Key)
                    .update_column(Column::Value)
                    .to_owned(),
            )
            .exec(&*db)
            .await?;
        Ok(())
    }
}

async fn save_paper<C: ConnectionTrait>(db: &C, keys: [&str; 2], value: &str) -> Result<()> {
    let colors: [u32; 2] = serde_json::from_str(value)?;
    let rows = keys
        .into_iter()
        .zip(colors)
        .map(|(key, color)| ActiveModel {
            key: Set(key.to_owned()),
            value: Set(color.to_string()),
        });
    Entity::insert_many(rows)
        .on_conflict(
            sea_orm::sea_query::OnConflict::column(Column::Key)
                .update_column(Column::Value)
                .to_owned(),
        )
        .exec_without_returning(db)
        .await?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn paper_pair_rolls_back_if_ink_fails() {
        let db = sea_orm::Database::connect("sqlite::memory:").await.unwrap();
        db.execute_unprepared("CREATE TABLE property(key TEXT PRIMARY KEY, value TEXT NOT NULL)")
            .await
            .unwrap();
        let keys = ["paper", "ink"];
        save_paper(&db, keys, "[1,2]").await.unwrap();
        save_paper(&db, keys, "[3,4]").await.unwrap();
        db.execute_unprepared("CREATE TRIGGER reject_ink BEFORE UPDATE ON property WHEN NEW.key='ink' BEGIN SELECT RAISE(ABORT,'ink rejected'); END").await.unwrap();
        assert!(save_paper(&db, keys, "[5,6]").await.is_err());
        assert!(save_paper(&db, keys, "[5]").await.is_err());
        for (key, expected) in keys.into_iter().zip(["3", "4"]) {
            let row = Entity::find_by_id(key).one(&db).await.unwrap().unwrap();
            assert_eq!(row.value, expected);
        }
    }
}
