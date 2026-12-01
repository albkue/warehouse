package = "warehouse-etl"
version = "dev-1"
source = {
   url = "git+https://example.invalid/warehouse.git"
}
description = {
   summary = "MoonScript-first multi-architecture TPC-H Data Warehouse ETL",
   license = "MIT"
}
dependencies = {
   "lua >= 5.1, < 5.2",
   "moonscript",
   "pgmoon",
   "luasocket",
   "luasec",
   "lua-cjson",
   "busted"
}
build = {
   type = "builtin",
   modules = {}
}
