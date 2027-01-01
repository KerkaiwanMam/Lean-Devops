SET lock_timeout = '2s';
ALTER TABLE customers ADD COLUMN name text, ALTER COLUMN fullname DROP NOT NULL;
