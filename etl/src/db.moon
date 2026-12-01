pgmoon = require "pgmoon"
socket = require "socket"

quote_ident = (ident) ->
  assert type(ident) == "string" and #ident > 0, "Identifier must be a non-empty string"
  '"' .. ident\gsub('"', '""') .. '"'

quote_literal = (val) ->
  if val == nil
    return "NULL"
  t = type val
  if t == "number"
    return tostring val
  if t == "boolean"
    return if val then "TRUE" else "FALSE"
  s = tostring val
  "'" .. s\gsub("'", "''") .. "'"

connect = (db_cfg) ->
  pg = pgmoon.new {
    host: db_cfg.host
    port: db_cfg.port
    database: db_cfg.database
    user: db_cfg.user
    password: db_cfg.password
    socket_type: "luasocket"
  }
  ok, err = pg\connect!
  unless ok
    error "Failed to connect to PostgreSQL (#{db_cfg.host}:#{db_cfg.port}/#{db_cfg.database}): #{tostring err}"
  pg

query = (pg, sql) ->
  res, err = pg\query sql
  if res == nil
    preview = sql\sub 1, 300
    error "SQL query failed: #{tostring err}\nSQL preview:\n#{preview}"
  res

exec_many = (pg, statements) ->
  for sql in *statements
    if sql and sql\match "%S"
      query pg, sql

with_transaction = (pg, fn) ->
  query pg, "BEGIN"
  ok, res = xpcall (-> fn(pg)), debug.traceback
  if ok
    query pg, "COMMIT"
    res
  else
    pcall -> query pg, "ROLLBACK"
    error res

measure_ms = (fn) ->
  t0 = socket.gettime!
  res = fn!
  dt = (socket.gettime! - t0) * 1000.0
  res, dt

{
  :connect
  :query
  :exec_many
  :with_transaction
  :quote_ident
  :quote_literal
  :measure_ms
}
