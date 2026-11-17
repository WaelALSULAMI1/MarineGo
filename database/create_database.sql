-- Usage: psql -U postgres -v db_password='<choose-a-password>' -f create_database.sql
\if :{?db_password}
\else
  \echo 'Missing variable: pass -v db_password=<value>'
  \quit
\endif

CREATE ROLE marinego WITH LOGIN PASSWORD :'db_password';
CREATE DATABASE marinego OWNER marinego ENCODING 'UTF8' TEMPLATE template0;
