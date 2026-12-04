# 数据库结构与重建指南

本目录保存结构清单、只读核对查询和第一阶段安全归档。现有三个 SQL 文件保留在仓库根目录，仍可按原路径追溯。线上核验结果见 [数据库安全说明](../DATABASE_SECURITY.md)。

## 表、字段与关系

| 表 | 字段与来源 | 约束、索引及关联 |
| --- | --- | --- |
| `flashcards` | 网页或数据库函数用到 `id`、`user_id`、`question`、`answer`、`category`、`level`、`review_count`、`next_review`、`created_at`、`updated_at`。FSRS 脚本明确添加 `memory_s double precision`、`memory_d double precision`、`memory_at timestamptz`，脚本没有为这三个字段指定默认值或非空约束。 | 由 `user_id` 表示数据归属。评分函数用 UUID 类型的参数查找卡片，网页以 `id` 进行导入写入。基础字段的正式类型、主键、外键、约束、默认值、可空性、索引及触发器均待核实。 |
| `review_logs` | 原始脚本定义 `user_id uuid NOT NULL`、`event_id text NOT NULL`、`study_day date NOT NULL`、`attempts integer NOT NULL`、`remembered integer NOT NULL`、`rating text NOT NULL`。FSRS 脚本另加可空的 `card_id uuid`、`reviewed_at timestamptz`。 | 主键是 `(user_id, event_id)`，PostgreSQL 会为主键建唯一索引。`user_id` 引用 `auth.users(id)`，删除用户会级联删除其记录。约束要求尝试数大于零、记住数介于零与尝试数之间，评分限于 `good`、`fuzzy`、`again`、`legacy`。`card_id` 关联卡片，现有脚本没有为它声明外键。 |
| `study_tasks` | 原始脚本定义 `user_id uuid`、`task_id uuid NOT NULL`、`ids uuid[] NOT NULL`、`done jsonb NOT NULL DEFAULT '{}'`。FSRS 脚本另加 `phase text NOT NULL DEFAULT 'main'`。 | `user_id` 是主键，每用户最多一行，带主键唯一索引。它引用 `auth.users(id)`，删除用户会级联删除其任务。`ids` 记录卡片编号，`done` 保存各卡的评分；脚本没有为数组成员声明到卡片表的外键。 |

表格里的结构来自仓库脚本。三个脚本均未声明额外的独立索引。生产数据库可能已有其他索引、约束、列默认值或触发器，应以结构查询结果为准。

## SQL 文件与依赖

| 文件 | 用途 |
| --- | --- |
| [supabase-review-logs.sql](../supabase-review-logs.sql) | 建立复习记录表、策略、授权和旧版评分函数，函数依赖 `flashcards`。RLS 与函数权限的设计与生产核验结果一致。 |
| [supabase-study-tasks.sql](../supabase-study-tasks.sql) | 建立学习任务表、策略、授权和任务评分函数，依赖前一步的评分函数。RLS 与函数权限的设计与生产核验结果一致。 |
| [supabase-fsrs.sql](../supabase-fsrs.sql) | 为三张表补充 FSRS 相关字段，以同一签名替换旧评分函数，依赖三张表均已存在。脚本采用 `CREATE OR REPLACE FUNCTION`，已有函数的授权沿用前一步。生产函数体和扩展字段需要进一步比对。 |
| [inspect-schema.sql](inspect-schema.sql) | 只读查询，列出表和字段、约束、索引、触发器、RLS、表及列权限和复习函数的权限。结果不包含学习记录。 |
| [archive/phase-1-security.sql](archive/phase-1-security.sql) | 用 SQL 注释归档生产确认的策略、函数权限和已执行的撤权语句。文件只有注释。 |

仓库目前缺少 `flashcards` 基础定义及其安全配置脚本。三个根目录脚本包含创建或替换对象、更新权限的语句。重复执行旧版评分脚本还可能把新评分逻辑替换回旧版。

## 未来怎样安全重建

1. 经授权后，从生产收集**仅结构**的定义，并与 [只读核对查询](inspect-schema.sql) 的结果交叉检查。除了表、策略和索引，也要内部核对函数定义、授权、触发器以及其他依赖。提交前审查导出内容，去除任何密钥、连接凭据和个人数据。
2. 使用独立的 Supabase 测试项目，核对项目编号。生产结构已核实后，选定一种建库来源。若使用完整的已审查结构快照，按该快照的依赖顺序建库。若使用仓库的分步脚本，先确认 Supabase Auth 可用，再建立已核实的 `flashcards` 及其安全配置，接着依次应用 `supabase-review-logs.sql`、`supabase-study-tasks.sql`、`supabase-fsrs.sql`。每一步先复核与生产定义的差异。
3. 在空库的基线权限中仅授予应用需要的权限，确认 `anon` 无卡片读取权限、`authenticated` 无卡片 `TRUNCATE` 权限，并保留复习函数预期的执行授权。历史修复语句仅供追溯。
4. 只用测试账号和测试卡片验证。检查两个账号之间的读取、编辑、删除隔离，验证访客访问、评分与排期。记录通过的结构版本和脚本顺序。
5. 如果以后需要迁移真实学习数据，单独制定备份、试恢复和切换计划。先在隔离环境确认用户编号和卡片、记录、任务的关联可保留，并验证恢复结果，再审批生产迁移。当前整理的文件只覆盖结构和安全配置。
