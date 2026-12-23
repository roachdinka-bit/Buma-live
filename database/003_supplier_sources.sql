BEGIN;

ALTER TABLE products
    ADD COLUMN supplier_provider text,
    ADD COLUMN supplier_url text,
    ADD CONSTRAINT products_supplier_source_valid CHECK (
      (supplier_provider IS NULL AND supplier_url IS NULL)
      OR (
        supplier_provider IS NOT NULL AND supplier_url IS NOT NULL
        AND supplier_provider IN ('pinduoduo', '1688', 'taobao')
        AND char_length(supplier_url) BETWEEN 1 AND 2048
      )
    );

COMMIT;
