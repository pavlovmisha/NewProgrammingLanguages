# src/18-nim-toml-to-env.nim
# Задание 18. Nim — TOML → .env с развёрнутыми именами ключей.
#
# Читает TOML-файл (секции и вложенные таблицы) и преобразует его в .env:
#   * имя ключа — путь через подчёркивание в UPPER_CASE
#     ([server.http] port = 80  →  SERVER_HTTP_PORT=80);
#   * поддерживаются строки, целые, вещественные, булевы и вложенные
#     таблицы (произвольной глубины);
#   * значения-строки выводятся в двойных кавычках «как есть».
# Результат пишется в .env-файл и дублируется в консоль.

import std/[strutils, os, sequtils, algorithm]

const DEMO_TOML = """
title = "TOML Example"

[server]
host = "0.0.0.0"
port = 8080
debug = true

[server.http]
port = 80
timeout = 30.5

[server.http.tls]
enabled = true
cert = "/etc/ssl/cert.pem"

[database]
url = "postgres://localhost/db"
pool_size = 10

[database.credentials]
user = "admin"
password = "s3cr3t"
"""

proc parseToml(content: string): seq[(string, string)] =
  var pairs: seq[(string, string)] = @[]
  var currentSection = ""

  for line in content.splitLines():
    let trimmed = line.strip()
    if trimmed.len == 0 or trimmed.startsWith("#"):
      continue

    if trimmed.startsWith("[") and trimmed.endsWith("]"):
      currentSection = trimmed[1 .. ^2].strip()
      continue

    let eqPos = trimmed.find('=')
    if eqPos == -1:
      continue

    let keyPart = trimmed[0 ..< eqPos].strip()
    let valuePart = trimmed[eqPos + 1 .. ^1].strip()

    var fullKey: string
    if currentSection.len > 0:
      fullKey = currentSection.replace(".", "_") & "_" & keyPart.replace(".", "_")
    else:
      fullKey = keyPart.replace(".", "_")
    fullKey = fullKey.toUpperAscii()

    var valueStr: string
    if valuePart.startsWith("\"") and valuePart.endsWith("\""):
      valueStr = "\"" & valuePart[1 .. ^2] & "\""
    elif valuePart.startsWith("'") and valuePart.endsWith("'"):
      valueStr = "\"" & valuePart[1 .. ^2] & "\""
    elif valuePart == "true" or valuePart == "false":
      valueStr = valuePart
    else:
      try:
        discard parseFloat(valuePart)
        valueStr = valuePart
      except ValueError:
        valueStr = "\"" & valuePart & "\""

    pairs.add((fullKey, valueStr))

  return pairs

proc convertTomlToEnv(inputFile: string): string =
  let content = readFile(inputFile)
  var pairs = parseToml(content)
  pairs.sort(proc (a, b: (string, string)): int = cmp(a[0], b[0]))

  var lines: seq[string] = @[]
  lines.add("# Generated from " & inputFile)
  lines.add("")
  for (k, v) in pairs:
    lines.add(k & "=" & v)
  return lines.join("\n") & "\n"

proc main() =
  let inputFile  = if paramCount() >= 1: paramStr(1) else: "config.toml"
  let outputFile = if paramCount() >= 2: paramStr(2) else: ".env"

  if not fileExists(inputFile):
    echo "File ", inputFile, " not found — generating demo."
    writeFile(inputFile, DEMO_TOML)

  var output: string
  try:
    output = convertTomlToEnv(inputFile)
  except CatchableError as e:
    echo "Error: ", e.msg
    quit(1)

  writeFile(outputFile, output)

  let entries = output.splitLines().filterIt(
    it.len > 0 and not it.startsWith("#")).len
  echo "Processed ", entries, " entry/entries"
  echo "Written to ", outputFile
  echo ""
  echo "--- Contents of ", outputFile, " ---"
  stdout.write(output)

main()