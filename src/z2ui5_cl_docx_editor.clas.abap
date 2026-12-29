CLASS z2ui5_cl_docx_editor DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA mv_delivery TYPE abap_bool.
    DATA mv_note TYPE string.
    DATA mv_rows TYPE string.
    DATA mv_customer TYPE string.
    DATA mv_number TYPE string.
    DATA mv_company TYPE string.
    DATA mv_address TYPE string.
    DATA mv_status TYPE string.
    DATA mv_type TYPE string.
    TYPES: BEGIN OF ty_field,
             name  TYPE string,
             value TYPE string,
           END OF ty_field.
    DATA mt_fields TYPE STANDARD TABLE OF ty_field WITH EMPTY KEY.
    DATA mv_preview TYPE string.
    DATA mv_original TYPE string.
    DATA mv_markers TYPE string.
    DATA mv_upload TYPE string.
    DATA mv_filename TYPE string.

  PROTECTED SECTION.
    TYPES: BEGIN OF ty_item,
             position TYPE string,
             number   TYPE string,
             name     TYPE string,
             quantity TYPE string,
             amount   TYPE p LENGTH 12 DECIMALS 2,
             currency TYPE c LENGTH 5,
           END OF ty_item,
           BEGIN OF ty_order,
             name     TYPE string,
             street   TYPE string,
             city     TYPE string,
             sender   TYPE string,
             company  TYPE string,
             date     TYPE d,
             number   TYPE string,
             currency TYPE c LENGTH 5,
             total    TYPE p LENGTH 12 DECIMALS 2,
             note     TYPE string,
             t_items  TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY,
           END OF ty_order.
    TYPES BEGIN OF ty_delivery.
    INCLUDE TYPE zabapdoc_cl_adoc_docx_demo=>ty_s_delivery.
    TYPES logo TYPE xstring.
    TYPES END OF ty_delivery.

    DATA client TYPE REF TO z2ui5_if_client.
    DATA mv_code TYPE string.
    DATA logo TYPE xstring.
    DATA template TYPE xstring.
    DATA document TYPE xstring.
    METHODS example.
    "! Takes an uploaded file as the template; the current one stays when the file is refused.
    METHODS open_template IMPORTING content TYPE xstring.
    "! Reads the template again and fills it with the current input.
    METHODS refresh.
    "! Fills a template with COMPANY and T_ITEMS from the item rows.
    METHODS fill_order.
    "! Fills the template with the sample delivery and the values typed for it.
    METHODS fill_delivery.
    "! Fills the plain text fields of mt_fields.
    METHODS fill_fields.
    METHODS view_display.
    METHODS download
      IMPORTING
        content  TYPE xstring
        mime     TYPE string
        filename TYPE string.

ENDCLASS.

CLASS z2ui5_cl_docx_editor IMPLEMENTATION.
  METHOD z2ui5_if_app~main.
    me->client = client.
    DATA(event) = client->get_event( ).
    DATA(with_delivery) = mv_delivery.
    TRY.
        IF client->check_on_init( ) OR event = `EXAMPLE`.
          CLEAR: mv_delivery, mv_note, logo.
          mv_number = `4711`.
          mv_company = `ACME GmbH`.
          mv_address = `Example Street 1`.
          mv_customer = `Example AG`.
          mv_rows = |P100;Paper;2 boxes;100.00\nP200;Ink;1 unit;50.00|.
          example( ).
        ENDIF.
        IF event = `DELIVERY`.
          mv_delivery = abap_true.
          template = zabapdoc_cl_adoc_docx_demo=>template( ).
          mv_customer = `Example AG`.
          mv_note = `Thank you for your order.`.
          CLEAR: mt_fields, logo.
        ENDIF.
        IF event = `PICTURE`.
          IF strlen( mv_upload ) > 2800000.
            RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Choose a logo smaller than 2 MB.`.
          ENDIF.
          logo = z2ui5_cl_utk_util_context=>conv_get_xstring_by_data_uri( mv_upload ).
          mv_delivery = abap_true.
        ENDIF.
        IF event = `UPLOAD`.
          IF strlen( mv_upload ) > 14000000.
            RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Choose a file smaller than 10 MB.`.
          ENDIF.
          open_template( z2ui5_cl_utk_util_context=>conv_get_xstring_by_data_uri( mv_upload ) ).
        ENDIF.
        mv_type = `Success`.
        " Downloads always use the current input, even without a prior preview.
        refresh( ).
        IF event = `TEMPLATE`.
          download( content  = template
                    mime     = `application/vnd.openxmlformats-officedocument.wordprocessingml.document`
                    filename = `template.docx` ).
        ENDIF.
        IF mv_type <> `Error`.
          IF event = `CODE`.
            download( content  = z2ui5_cl_utk_util_context=>conv_get_xstring_by_string( mv_code )
                      mime     = `text/plain`
                      filename = `fields.abap` ).
          ENDIF.
          IF event = `DOCX` AND mv_type = `Success`.
            download( content  = document
                      mime     = `application/vnd.openxmlformats-officedocument.wordprocessingml.document`
                      filename = `filled.docx` ).
          ENDIF.
        ENDIF.
      CATCH cx_root INTO DATA(error).
        mv_type = `Error`.
        mv_status = error->get_text( ).
        IF event = `PICTURE`.
          " the logo is not used: the template goes on as before
          CLEAR logo.
          mv_delivery = with_delivery.
        ENDIF.
        CLEAR: document, mv_preview.
    ENDTRY.
    CLEAR: mv_upload, mv_filename.
    view_display( ).
  ENDMETHOD.

  METHOD example.
    DATA(doc) = zabapdoc_cl_adoc_docx=>create( ).
    doc->heading( `Order {ORDER_ID}` ).
    doc->paragraph( `Dear {CUSTOMER},` ).
    doc->paragraph( `Your order {ORDER_ID} is ready for collection at {LOCATION}.` ).
    template = doc->render( ).
    mt_fields = VALUE #( ( name = `CUSTOMER` value = `Alex Miller` )
                         ( name = `ORDER_ID` value = `4711` )
                         ( name = `LOCATION` value = `Dock 4` ) ).
  ENDMETHOD.

  METHOD open_template.
    " raises for a file that is no Word document, before anything is replaced
    zabapdoc_cl_adoc_docx=>read( content ).
    CLEAR: mt_fields, logo, mv_delivery.
    template = content.
  ENDMETHOD.

  METHOD refresh.
    DATA fields LIKE mt_fields.
    DATA markers TYPE string_table.
    CLEAR: document, mv_preview, mv_original, mv_markers, mv_code.
    DATA(unsupported) = abap_false.
    DATA(has_items) = abap_false.
    DATA(reader) = zabapdoc_cl_adoc_docx=>read( template ).
    mv_original = reader->text( ).
    LOOP AT reader->placeholders( ) INTO DATA(tag).
      DATA(key) = to_upper( tag-name ).
      INSERT |{ tag-name }  { tag-kind }  { tag-format }| INTO TABLE markers.
      IF key = `T_ITEMS`.
        has_items = abap_true.
      ENDIF.
      IF tag-kind <> `value` OR tag-table IS NOT INITIAL OR tag-format IS NOT INITIAL OR key IS INITIAL
          OR strlen( key ) > 30 OR key CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789` OR key(1) CO `0123456789`.
        unsupported = abap_true.
        CONTINUE.
      ENDIF.
      IF NOT line_exists( fields[ name = key ] ).
        INSERT VALUE #( name = key value = VALUE #( mt_fields[ name = key ]-value OPTIONAL ) ) INTO TABLE fields.
      ENDIF.
    ENDLOOP.
    mt_fields = fields.
    mv_markers = concat_lines_of( table = markers
                                  sep   = |\n| ).
    IF has_items = abap_true AND line_exists( fields[ name = `COMPANY` ] ).
      fill_order( ).
    ELSEIF mv_delivery = abap_true.
      fill_delivery( ).
    ELSEIF unsupported = abap_true OR fields IS INITIAL OR lines( fields ) > 200.
      mv_type = `Error`.
      mv_status = `Use 1 to 200 plain text fields like {NAME}. Nested fields, formats, loops, pictures and conditions are inspection only.`.
    ELSE.
      fill_fields( ).
    ENDIF.
  ENDMETHOD.

  METHOD fill_order.
    DATA rows TYPE string_table.
    DATA parts TYPE string_table.
    DATA(order) = VALUE ty_order( name = mv_customer street = mv_address city = `10115 Berlin`
                                  sender = mv_company company = mv_company date = `20261222` number = mv_number currency = `EUR` note = mv_note ).
    SPLIT replace( val  = mv_rows
                   sub  = |\r|
                   with = ``
                   occ  = 0 ) AT |\n| INTO TABLE rows.
    LOOP AT rows INTO DATA(line).
      DATA(idx) = sy-tabix.
      " the line break at the end of pasted rows and an empty row between them are no item
      IF condense( line ) = ``.
        CONTINUE.
      ENDIF.
      SPLIT line AT `;` INTO TABLE parts.
      IF lines( parts ) <> 4 OR condense( parts[ 4 ] ) = ``.
        RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = |Row { idx }: use material;name;quantity;amount.|.
      ENDIF.
      " a comma is no part of a number here: 1,200 means something else in every country
      DATA(text) = replace( val  = condense( parts[ 4 ] )
                            sub  = `,`
                            with = `?` ).
      TRY.
          DATA(amount) = CONV ty_item-amount( text ).
        CATCH cx_sy_conversion_error.
          RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = |Row { idx }: write the amount "{ condense( parts[ 4 ] ) }" as a number like 100.00.|.
      ENDTRY.
      DATA(item) = VALUE ty_item( position = |{ lines( order-t_items ) + 1 }| number = parts[ 1 ] name = parts[ 2 ] quantity = parts[ 3 ] amount = amount currency = order-currency ).
      INSERT item INTO TABLE order-t_items.
      order-total = order-total + amount.
    ENDLOOP.
    IF order-t_items IS INITIAL OR lines( order-t_items ) > 100.
      RAISE EXCEPTION TYPE z2ui5_cx_utk_util_error EXPORTING val = `Enter 1 to 100 order items.`.
    ENDIF.
    CLEAR mt_fields.
    document = zabapdoc_cl_adoc_docx=>fill_strict( template = template
                                                   data     = order ).
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    mv_status = |Business template / { lines( order-t_items ) } items / { order-total } EUR / sample city and date|.
    mv_code = concat_lines_of(
      table = VALUE string_table(
        ( `TYPES: BEGIN OF ty_item, position TYPE string, number TYPE string, name TYPE string, quantity TYPE string, amount TYPE p LENGTH 12 DECIMALS 2, currency TYPE c LENGTH 5, END OF ty_item,` )
        ( `BEGIN OF ty_order, name TYPE string, street TYPE string, city TYPE string, sender TYPE string, company TYPE string, date TYPE d, number TYPE string,` )
        ( `currency TYPE c LENGTH 5, total TYPE p LENGTH 12 DECIMALS 2, note TYPE string, t_items TYPE STANDARD TABLE OF ty_item WITH EMPTY KEY, END OF ty_order.` ) )
      sep   = |\n| ).
  ENDMETHOD.

  METHOD fill_delivery.
    DATA(delivery) = CORRESPONDING ty_delivery( zabapdoc_cl_adoc_docx_demo=>data( ) ).
    delivery-customer-name = mv_customer.
    delivery-number = mv_number.
    delivery-note = mv_note.
    delivery-logo = logo.
    document = zabapdoc_cl_adoc_docx=>fill_strict( template = template
                                                   data     = delivery ).
    " only now: the values stay when the template does not take delivery data
    CLEAR mt_fields.
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    mv_status = |Delivery / { lines( delivery-t_items ) } sample items|.
    mv_code = |TYPES BEGIN OF ty_delivery.\nINCLUDE TYPE zabapdoc_cl_adoc_docx_demo=>ty_s_delivery.\nTYPES logo TYPE xstring.\nTYPES END OF ty_delivery.|.
  ENDMETHOD.

  METHOD fill_fields.
    DATA names TYPE string_table.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    DATA(empty) = 0.
    mv_code = `TYPES BEGIN OF ty_fields.`.
    LOOP AT mt_fields INTO DATA(field).
      INSERT field-name INTO TABLE names.
      mv_code = |{ mv_code }\nTYPES { field-name } TYPE string.|.
      IF field-value IS INITIAL.
        empty = empty + 1.
      ENDIF.
    ENDLOOP.
    mv_code = |{ mv_code }\nTYPES END OF ty_fields.|.
    DATA(buffer) = z2ui5_cl_utk_util_context=>rtti_create_tab_by_names( names ).
    ASSIGN buffer->* TO <rows>.
    INSERT INITIAL LINE INTO TABLE <rows> ASSIGNING FIELD-SYMBOL(<row>).
    LOOP AT mt_fields INTO field.
      ASSIGN COMPONENT field-name OF STRUCTURE <row> TO FIELD-SYMBOL(<value>).
      IF sy-subrc = 0.
        <value> = field-value.
      ENDIF.
    ENDLOOP.
    DATA(filled) = zabapdoc_cl_adoc_docx=>fill_with_log( template = template
                                                         data     = <row> ).
    DATA(missing) = filled->missing( ).
    IF missing IS NOT INITIAL.
      mv_type = `Error`.
      mv_status = |Unresolved fields: { concat_lines_of( table = missing
                                                         sep   = `, ` ) }|.
      RETURN.
    ENDIF.
    document = filled->document( ).
    mv_preview = zabapdoc_cl_adoc_docx=>read( document )->text( ).
    IF empty > 0.
      mv_type = `Warning`.
      mv_status = |{ empty } empty field{ COND #( WHEN empty > 1 THEN `s` ) }. Supply every value before downloading the document.|.
    ELSE.
      mv_status = |{ lines( names ) } field{ COND #( WHEN lines( names ) > 1 THEN `s` ) } filled. The Word file retains the template formatting.|.
    ENDIF.
  ENDMETHOD.

  METHOD download.
    DATA(uri) = |data:{ mime };base64,{ z2ui5_cl_utk_util_context=>conv_encode_x_base64( content ) }|.
    client->follow_up_action( val   = z2ui5_if_client=>cs_event-download_b64_file
                              t_arg = VALUE string_table( ( uri ) ( filename ) ) ).
  ENDMETHOD.

  METHOD view_display.
    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( )->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns` v = `sap.m`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns:l` v = `sap.ui.layout`
        )->a( n = `xmlns:z2ui5` v = `z2ui5.cc`
        )->a( n = `displayBlock` v = `true`
        )->a( n = `height` v = `100%` ).
    DATA(page) = view->ele( `Page`
        )->a( n = `title` v = `Word Template Editor`
        )->a( n = `showNavButton` b = client->check_app_prev_stack( )
        )->a( n = `navButtonPress` v = client->_event_nav_app_leave( ) ).
    DATA(node) = page->ele( `subHeader` ).
    DATA(bar) = node->ele( `OverflowToolbar` ).
    bar->tag( `Button`
        )->a( n = `text` v = `Example`
        )->a( n = `press` v = client->_event( `EXAMPLE` )
        )->a( n = `icon` v = `sap-icon://education` ).
    bar->tag( n = `FileUploader` ns = `z2ui5`
        )->a( n = `value` v = client->_bind( mv_upload )
        )->a( n = `path` v = client->_bind( mv_filename )
        )->a( n = `buttonText` v = `Open template`
        )->a( n = `buttonOnly` v = `true`
        )->a( n = `fileType` v = `docx`
        )->a( n = `checkDirectUpload` v = `true`
        )->a( n = `upload` v = client->_event( `UPLOAD` ) ).
    bar->tag( `Button`
        )->a( n = `text` v = `Template`
        )->a( n = `press` v = client->_event( `TEMPLATE` )
        )->a( n = `icon` v = `sap-icon://download` ).
    bar->tag( `Button`
        )->a( n = `text` v = `Filled DOCX`
        )->a( n = `press` v = client->_event( `DOCX` )
        )->a( n = `icon` v = `sap-icon://download` ).
    bar->tag( `Button` )->a( n = `text` v = `Delivery example` )->a( n = `press` v = client->_event( `DELIVERY` ) ).
    bar->tag( `Button` )->a( n = `text` v = `ABAP` )->a( n = `press` v = client->_event( `CODE` ) ).
    bar->tag( `ToolbarSpacer` ).
    bar->tag( `Button`
        )->a( n = `text` v = `Preview`
        )->a( n = `press` v = client->_event( `RUN` )
        )->a( n = `icon` v = `sap-icon://refresh`
        )->a( n = `type` v = `Emphasized` ).
    bar->tag( `Link` )->a( n = `text` v = `Studio` )->a( n = `href` v = `https://abap-documents.github.io/app-document-studio/` )->a( n = `target` v = `_blank` ).
    bar->tag( `Link` )->a( n = `text` v = `Docs` )->a( n = `href` v = `https://abap-documents.github.io/docs/` )->a( n = `target` v = `_blank` ).
    DATA(body) = page->ele( `VBox`
        )->a( n = `class` v = `sapUiResponsiveContentPadding` ).
    body->tag( `MessageStrip`
        )->a( n = `text` v = client->_bind( mv_status )
        )->a( n = `type` v = client->_bind( mv_type )
        )->a( n = `showIcon` v = `true`
        )->a( n = `class` v = `sapUiSmallMarginBottom` ).
    DATA(grid) = body->ele( n = `Grid` ns = `l`
        )->a( n = `defaultSpan` v = `XL6 L6 M12 S12`
        )->a( n = `hSpacing` v = `1`
        )->a( n = `vSpacing` v = `1`
        )->a( n = `containerQuery` v = `true` ).
    DATA(left) = grid->ele( `Panel`
        )->a( n = `headerText` v = `Template fields` ).
    DATA(right) = grid->ele( `Panel`
        )->a( n = `headerText` v = `Document text` ).
    left->tag( `Text`
        )->a( n = `text` v = `Open a DOCX with simple text placeholders or download the sample template.` ).
    DATA(list) = left->ele( `Table`
        )->a( n = `items` v = client->_bind( mt_fields )
        )->a( n = `noDataText` v = `No entries`
        )->a( n = `growing` v = `true`
        )->a( n = `growingThreshold` v = `30` ).
    node = list->ele( `columns` ).
    DATA(cell) = node->ele( `Column` ).
    cell->tag( `Text`
        )->a( n = `text` v = `Field` ).
    cell = node->ele( `Column`
        )->a( n = `minScreenWidth` v = `Tablet`
        )->a( n = `demandPopin` v = `true` ).
    cell->tag( `Text`
        )->a( n = `text` v = `Replacement` ).
    node = list->ele( `items` ).
    cell = node->ele( `ColumnListItem` ).
    node = cell->ele( `cells` ).
    node->tag( `Text`
        )->a( n = `text` v = `{NAME}` ).
    node->tag( `Input`
        )->a( n = `value` v = `{VALUE}` ).
    left->tag( `Label`
        )->a( n = `text` v = `Detected placeholders`
        )->a( n = `labelFor` v = `markers`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    left->tag( `TextArea`
        )->a( n = `id` v = `markers`
        )->a( n = `value` v = client->_bind( mv_markers )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `5`
        )->a( n = `editable` v = `false` ).
    right->tag( `Label`
        )->a( n = `text` v = `Filled preview`
        )->a( n = `labelFor` v = `preview`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    right->tag( `TextArea`
        )->a( n = `id` v = `preview`
        )->a( n = `value` v = client->_bind( mv_preview )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `12`
        )->a( n = `editable` v = `false` ).
    right->tag( `Label`
        )->a( n = `text` v = `Original template`
        )->a( n = `labelFor` v = `original`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    right->tag( `TextArea`
        )->a( n = `id` v = `original`
        )->a( n = `value` v = client->_bind( mv_original )
        )->a( n = `width` v = `100%`
        )->a( n = `rows` v = `8`
        )->a( n = `editable` v = `false` ).

    node = body->ele( `Panel` )->a( n = `headerText` v = `Delivery template with repeating items and optional note` ).
    node->tag( `Link` )->a( n = `text` v = `Quotation, order confirmation and pro forma templates` )->a( n = `href` v = `https://github.com/abap-documents/templates/tree/main/word`
        )->a( n = `target` v = `_blank` )->a( n = `class` v = `sapUiTinyMarginEnd` ).
    node->tag( `Text` )->a( n = `text` v = `Business templates use a sample city, a sample date and EUR. Enter material, name, quantity and amount separated by semicolons.` ).
    node->tag( `Label` )->a( n = `text` v = `Order items` )->a( n = `labelFor` v = `rows` )->a( n = `width` v = `100%` )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `TextArea` )->a( n = `id` v = `rows` )->a( n = `value` v = client->_bind( mv_rows ) )->a( n = `width` v = `100%` ).
    node->tag( `CheckBox` )->a( n = `text` v = `Use delivery data for this template` )->a( n = `selected` v = client->_bind( mv_delivery ) ).
    node->tag( `Label`
        )->a( n = `text` v = `Order number`
        )->a( n = `labelFor` v = `number`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `Input`
        )->a( n = `id` v = `number`
        )->a( n = `value` v = client->_bind( mv_number ) ).
    node->tag( `Label`
        )->a( n = `text` v = `Company for business templates`
        )->a( n = `labelFor` v = `company`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `Input`
        )->a( n = `id` v = `company`
        )->a( n = `value` v = client->_bind( mv_company ) ).
    node->tag( `Label`
        )->a( n = `text` v = `Street for business templates`
        )->a( n = `labelFor` v = `street`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `Input`
        )->a( n = `id` v = `street`
        )->a( n = `value` v = client->_bind( mv_address ) ).
    node->tag( `Label`
        )->a( n = `text` v = `Customer name`
        )->a( n = `labelFor` v = `customer`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `Input`
        )->a( n = `id` v = `customer`
        )->a( n = `value` v = client->_bind( mv_customer ) ).
    node->tag( `Label`
        )->a( n = `text` v = `Note (printed only when it is filled)`
        )->a( n = `labelFor` v = `note`
        )->a( n = `width` v = `100%`
        )->a( n = `class` v = `sapUiSmallMarginTop` ).
    node->tag( `TextArea`
        )->a( n = `id` v = `note`
        )->a( n = `value` v = client->_bind( mv_note )
        )->a( n = `width` v = `100%`
        )->a( n = `placeholder` v = `Paste a text block for the conditional note` ).
    node->tag( n = `FileUploader` ns = `z2ui5`
        )->a( n = `value` v = client->_bind( mv_upload )
        )->a( n = `path` v = client->_bind( mv_filename )
        )->a( n = `buttonText` v = `Delivery logo`
        )->a( n = `buttonOnly` v = `true`
        )->a( n = `fileType` v = `png,jpg,jpeg`
        )->a( n = `checkDirectUpload` v = `true`
        )->a( n = `upload` v = client->_event( `PICTURE` ) ).
    client->view_display( view->stringify( ) ).
  ENDMETHOD.
ENDCLASS.
