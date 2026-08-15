ad_include_contract {
    Reusable form UI to create a new category tree. When 'object_id'
    is specified, it will also map the new tree to corresponding
    acs_object.
} {
    tree_id:naturalnum,optional
    {locale ""}
    object_id:naturalnum,optional
    ctx_id:naturalnum,optional
}

set package_id [expr {[info exists ctx_id] ? $ctx_id : [ad_conn package_id]}]

set languages [lang::system::get_locale_options]

ad_form -name tree_form \
    -mode [expr {[ad_form_new_p -key tree_id] ? "edit" : "display"}] \
    -action tree-form \
    -export { locale object_id ctx_id } \
    -form {
    {tree_id:key}
    {tree_name:text {label "#acs-subsite.Name#"} {html {size 50 maxlength 50}}}
    {language:text(select) {label "#categories.Language#"} {options $languages}}
    {description:text(textarea),optional {label "#categories.Description#"} {html {rows 5 cols 80}}}
} -new_request {
    permission::require_permission -object_id $package_id -privilege category_admin
    set language [expr {$locale eq "" ? [ad_conn locale] : $locale}]
} -edit_request {
    permission::require_permission -object_id $tree_id -privilege category_tree_write
    set action Edit
    lassign [category_tree::get_translation $tree_id $locale] tree_name description
    set language [expr {$locale eq "" ? [ad_conn locale] : $locale}]
} -on_submit {
    set description [util_close_html_tags $description 4000]
} -new_data {
    db_transaction {

        category_tree::add -tree_id $tree_id \
            -name $tree_name \
            -description $description \
            -locale $language \
            -context_id $package_id

        if {[info exists object_id]} {
            category_tree::map -tree_id $tree_id -object_id $object_id
            set return_url [export_vars -no_empty -base object-map {
                {locale $language} object_id ctx_id
            }]
        } else {
            set return_url [export_vars -no_empty -base tree-view {
                tree_id {locale $language} ctx_id
            }]
        }

    }
} -edit_data {
    category_tree::update \
        -tree_id $tree_id \
        -name $tree_name \
        -description $description \
        -locale $language

    set return_url [export_vars -no_empty -base tree-view {
        tree_id {locale $language} object_id ctx_id
    }]
} -after_submit {
    ad_returnredirect $return_url
    ad_script_abort
}


# Local variables:
#    mode: tcl
#    tcl-indent-level: 4
#    indent-tabs-mode: nil
# End:
