-- 只读检查。以下查询只访问 PostgreSQL 的结构和权限目录。
-- 在 SQL Editor 中分段运行，可分别查看各组结果。

-- 表和字段，包括数据类型、可空性和默认值。
select c.relname as table_name, c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced, a.attname as column_name,
       format_type(a.atttypid, a.atttypmod) as column_type,
       a.attnotnull as not_null, pg_get_expr(d.adbin, d.adrelid) as default_expression,
       a.attidentity as identity_kind, a.attgenerated as generated_kind
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
join pg_attribute a on a.attrelid = c.oid and a.attnum > 0 and not a.attisdropped
left join pg_attrdef d on d.adrelid = c.oid and d.adnum = a.attnum
where n.nspname = 'public' and c.relkind in ('r', 'p')
  and c.relname in ('flashcards', 'review_logs', 'study_tasks')
order by c.relname, a.attnum;

-- 主键、外键和其他约束。
select c.relname as table_name, k.conname as constraint_name,
       pg_get_constraintdef(k.oid) as definition
from pg_constraint k
join pg_class c on c.oid = k.conrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public'
  and c.relname in ('flashcards', 'review_logs', 'study_tasks')
order by c.relname, k.conname;

-- 索引，包括支持主键和唯一约束的索引。
select tablename, indexname, indexdef
from pg_indexes
where schemaname = 'public'
  and tablename in ('flashcards', 'review_logs', 'study_tasks')
order by tablename, indexname;

-- 自定义触发器。
select c.relname as table_name, t.tgname as trigger_name,
       pg_get_triggerdef(t.oid) as definition
from pg_trigger t
join pg_class c on c.oid = t.tgrelid
join pg_namespace n on n.oid = c.relnamespace
where n.nspname = 'public' and not t.tgisinternal
  and c.relname in ('flashcards', 'review_logs', 'study_tasks')
order by c.relname, t.tgname;

-- RLS 策略及其读写条件。
select tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies
where schemaname = 'public'
  and tablename in ('flashcards', 'review_logs', 'study_tasks')
order by tablename, policyname;

-- 角色的有效权限。读取、新增和修改同时检查列级授权。
select c.relname as table_name, r.rolname as role_name, r.rolbypassrls,
       has_schema_privilege(r.oid, n.oid, 'USAGE') as can_use_schema,
       has_any_column_privilege(r.oid, c.oid, 'SELECT') as can_select_any_column,
       has_any_column_privilege(r.oid, c.oid, 'INSERT') as can_insert_any_column,
       has_any_column_privilege(r.oid, c.oid, 'UPDATE') as can_update_any_column,
       has_table_privilege(r.oid, c.oid, 'DELETE') as can_delete,
       has_table_privilege(r.oid, c.oid, 'TRUNCATE') as can_truncate
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
cross join pg_roles r
where n.nspname = 'public' and c.relkind in ('r', 'p')
  and c.relname in ('flashcards', 'review_logs', 'study_tasks')
  and r.rolname in ('anon', 'authenticated', 'postgres', 'service_role')
order by c.relname, r.rolname;

-- 两个评分函数的签名、权限模式及 API 角色执行权限。
select p.oid::regprocedure::text as function_signature,
       case when p.prosecdef then 'SECURITY DEFINER'
            else 'SECURITY INVOKER' end as security_mode,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public' and p.prokind = 'f'
  and p.proname in ('record_flashcard_review', 'record_task_review')
order by function_signature;
