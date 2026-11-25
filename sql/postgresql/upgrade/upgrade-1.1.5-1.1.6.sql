-- Add names only to signatures verified against the current install SQL.
-- Prefix names to avoid collisions with the aliases in legacy bodies.
do $$
declare
    target record;
    definition text;
begin
    for target in
        with expected(function_name, input_types, input_names) as (
            values
            ('category__del', 'integer', 'category_id'),
            ('category__edit', 'integer,varchar,varchar,varchar,timestamptz,integer,varchar', 'category_id,locale,name,description,modifying_date,modifying_user,modifying_ip'),
            ('category__name', 'integer', 'category_id'),
            ('category__new_translation', 'integer,varchar,varchar,varchar,timestamptz,integer,varchar', 'category_id,locale,name,description,modifying_date,modifying_user,modifying_ip'),
            ('category__phase_in', 'integer', 'category_id'),
            ('category__phase_out', 'integer', 'category_id'),
            ('category_link__del', 'integer', 'link_id'),
            ('category_link__new', 'integer,integer', 'from_category_id,to_category_id'),
            ('category_synonym__convert_string', 'varchar', 'name'),
            ('category_synonym__del', 'integer', 'synonym_id'),
            ('category_synonym__edit', 'integer,varchar,varchar', 'synonym_id,new_name,locale'),
            ('category_synonym__get_similarity', 'integer,integer,bigint', 'len1,len2,matches'),
            ('category_synonym__new', 'varchar,varchar,integer,integer', 'name,locale,category_id,synonym_id'),
            ('category_synonym__reindex', 'integer,varchar,varchar', 'synonym_id,name,locale'),
            ('category_synonym__search', 'varchar,varchar', 'search_text,locale'),
            ('category_tree__check_nested_ind', 'integer', 'tree_id'),
            ('category_tree__copy', 'integer,integer,integer,varchar', 'source_tree,dest_tree,creation_user,creation_ip'),
            ('category_tree__del', 'integer', 'tree_id'),
            ('category_tree__name', 'integer', 'tree_id'),
            ('category_tree__new_translation', 'integer,varchar,varchar,varchar,timestamptz,integer,varchar', 'tree_id,locale,tree_name,description,modifying_date,modifying_user,modifying_ip'),
            ('category_tree__unmap', 'integer,integer', 'object_id,tree_id')
        )
        select p.oid, n.nspname, p.proname, arguments.signature
          from expected e
          join pg_proc p on p.oid = to_regprocedure(
              format('%I.%I(%s)', current_schema(), e.function_name, e.input_types))
          join pg_namespace n on n.oid = p.pronamespace
          cross join lateral (
              select string_agg(
                         format('%I %s', 'arg_' || a.arg_name, format_type(a.type_oid, null)),
                         ', ' order by a.position) as signature
                from unnest(p.proargtypes::oid[], string_to_array(e.input_names, ','))
                     with ordinality as a(type_oid, arg_name, position)
          ) arguments
         where p.prokind = 'f'
           and p.proargnames is null
           and p.proargmodes is null
           and p.pronargdefaults = 0
           and p.pronargs = cardinality(string_to_array(e.input_names, ','))
           and p.pronargs = (
               select count(*) from acs_function_args a
                where a.function = upper(e.function_name)
           )
           and not exists (
               select 1 from acs_function_args a
                where a.function = upper(e.function_name)
                  and (a.arg_seq < 1 or a.arg_seq > p.pronargs)
           )
           and e.input_names = (
               select string_agg(lower(a.arg_name), ',' order by a.arg_seq)
                 from acs_function_args a
                where a.function = upper(e.function_name)
           )
           and not exists (
               select 1 from pg_proc other
                where other.proname = p.proname
                  and other.pronargs = p.pronargs
                  and other.oid <> p.oid
           )
    loop
        definition := pg_get_functiondef(target.oid);
        execute format('CREATE OR REPLACE FUNCTION %I.%I(%s)',
                       target.nspname, target.proname, target.signature)
                || substr(definition, strpos(definition, chr(10)));
    end loop;
end;
$$;
