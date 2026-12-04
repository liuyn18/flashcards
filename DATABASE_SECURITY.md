# FlashCards 数据库安全

本记录基于维护者提供的生产核验结果，以及对 `main` 提交 `7d3d336` 中三个 SQL 文件和网页调用的复核。本次整理没有连接生产数据库。生产配置的核验结论来自维护者，仓库脚本反映代码中可追溯的定义。

## 已核验的生产配置

| 对象 | 已确认结果 |
| --- | --- |
| `public.flashcards` | RLS 已开启。策略 `Users manage own flashcards` 适用于 `authenticated`，用 `auth.uid() = user_id` 检查数据归属。维护者以 `anon` 测试直接读取，数据库返回 `permission denied`。 |
| `public.review_logs` | RLS 已开启。`Insert own reviews` 限制新增本人记录，`Read own reviews` 限制读取本人记录。 |
| `public.study_tasks` | RLS 已开启。`Own study task` 用 `auth.uid() = user_id` 限制数据归属。 |
| `record_flashcard_review`、`record_task_review` | 两个函数均为 `SECURITY INVOKER`，也就是使用调用者自己的权限。维护者确认两者有身份和归属检查。`anon` 无执行权，`authenticated` 可执行。仓库里的任务函数通过当前用户限定任务，并把卡片归属检查交给评分函数。 |

RLS 按行决定账号能操作哪些记录。表权限决定账号能否执行读取、新增、修改等操作。`TRUNCATE` 是清空整张表的单独权限，RLS 不会逐行拦截。

## 已完成的修复

维护者已在生产执行 `REVOKE TRUNCATE ON TABLE public.flashcards FROM authenticated`，并确认 `authenticated` 已无该权限。此次撤权保留了 `postgres` 和 `service_role` 的原有权限。历史语句归档在 [生产安全记录](database/archive/phase-1-security.sql)，无需再次执行。

## 权限与密钥

- 仓库脚本给 `review_logs` 的登录用户授权为读取、新增，给 `study_tasks` 的授权为读取、新增、修改。生产环境的完整授权清单仍需核对，包括从其他角色继承的权限。
- 浏览器使用 Supabase 的 `sb_publishable_` 公开密钥。数据隔离由表权限和 RLS 共同保证。
- `service_role` 密钥、AI 模型密钥、数据库密码和连接字符串应留在相应服务的私密配置中。结构归档只收录经过审查的数据库定义。

## 后续待办

1. 补齐生产 `flashcards` 的字段类型、默认值、可空性、主键、外键、约束和索引。取得三张表的完整生产定义，核对已有脚本中两张表的约束和索引是否与生产一致。
2. 核对三张表的实际授权及策略全文，特别是 `flashcards` 的操作范围、写入归属检查和访客的完整授权。核对是否有 API 可访问的视图或其他函数间接访问这些表。
3. 取得生产两个复习函数的准确签名、函数体和执行权限，与仓库版本比较。已有核验结果覆盖安全模式和归属检查，函数版本仍待确认。
4. 补齐结构后，在独立测试项目用两个测试账号和未登录访客验证访问边界、评分保存和必要的现有操作。

表结构清单、脚本顺序和未来重建步骤见 [数据库指南](database/README.md)。
