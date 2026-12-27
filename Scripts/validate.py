#!/usr/bin/env python3
"""Checks Shared/content and the example export against Shared/schemas. Needs nothing but Python.

  Scripts/validate.py                 all content files
  Scripts/validate.py <file> <schema> one file, e.g. an export

Covers the part of JSON Schema these files use and stops if a schema uses anything else.
"""
import json, pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent / "Shared"
TYPES = {"object": dict, "array": list, "string": str, "boolean": bool, "integer": int, "number": (int, float)}
KNOWN = {"$schema", "$id", "$defs", "$ref", "title", "description", "type", "required", "properties", "additionalProperties", "propertyNames", "items", "minItems", "enum", "const",
         "minimum", "maximum", "exclusiveMinimum", "minLength", "pattern"}


def check(value, schema, top, path="$"):
    if unknown := schema.keys() - KNOWN:
        sys.exit(f"{path}: the schema uses {unknown}, which this script does not know")
    if "$ref" in schema:
        yield from check(value, top["$defs"][schema["$ref"].split("/")[-1]], top, path)
    if "const" in schema and value != schema["const"]:
        yield f"{path}: expected {schema['const']!r}"
    if "enum" in schema and value not in schema["enum"]:
        yield f"{path}: {value!r} is not one of {schema['enum']}"
    if "type" in schema:
        numeric = schema["type"] in ("integer", "number")
        if not isinstance(value, TYPES[schema["type"]]) or (numeric and isinstance(value, bool)):
            yield f"{path}: expected {schema['type']}, found {value!r}"
            return
    if isinstance(value, str):
        if len(value) < schema.get("minLength", 0): yield f"{path}: empty"
        if "pattern" in schema and not re.search(schema["pattern"], value): yield f"{path}: {value!r} has the wrong form"
    elif isinstance(value, (int, float)) and not isinstance(value, bool):
        if value < schema.get("minimum", value) or value > schema.get("maximum", value): yield f"{path}: {value} is out of range"
        if "exclusiveMinimum" in schema and value <= schema["exclusiveMinimum"]: yield f"{path}: {value} is too small"
    elif isinstance(value, list):
        if len(value) < schema.get("minItems", 0): yield f"{path}: too few entries"
        for index, item in enumerate(value): yield from check(item, schema.get("items", {}), top, f"{path}[{index}]")
    elif isinstance(value, dict):
        properties, extra = schema.get("properties", {}), schema.get("additionalProperties", True)
        for name in schema.get("required", []):
            if name not in value: yield f"{path}: {name} is missing"
        for name, item in value.items():
            if "propertyNames" in schema: yield from check(name, schema["propertyNames"], top, f"{path}.{name}")
            if name in properties: yield from check(item, properties[name], top, f"{path}.{name}")
            elif extra is False: yield f"{path}: {name} is not allowed"
            elif isinstance(extra, dict): yield from check(item, extra, top, f"{path}.{name}")


pairs = [(pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]))] if len(sys.argv) == 3 else [
    *((root / f"content/{name}.json", root / f"schemas/{name}.schema.json") for name in ("protocols", "evidence", "articles", "safety-policy", "recommendation-rules")),
    (root / "fixtures/export.json", root / "schemas/export.schema.json"),
]
failed = False
for file, schema_file in pairs:
    schema = json.loads(schema_file.read_text())
    problems = list(check(json.loads(file.read_text()), schema, schema))
    failed |= bool(problems)
    print(f"{file.name}: " + ("ok" if not problems else f"{len(problems)} problems\n  " + "\n  ".join(problems[:20])))
sys.exit(failed)
