#!/usr/bin/env python3
"""Generates the R client from one of the kernel's contracts.

Reads schema/exponential-$CONTRACT.openapi.json (OpenAPI 3.1; CONTRACT=core|extended, default core) and writes
R/generated.R: the schema hash, every schema of the contract as a list (its fields, their types, which are required,
the values of an enum) and every operation (its HTTP method, its path, its parameters, its request body, the schema
of its answer). R/client.R makes a call of each operation (exp_call). It also writes R/generated-operations.R: an
exported function, with its roxygen documentation, for every operation that R/operations.R does not write by hand
(HAND_WRITTEN). Never edit the generated files: change this generator and run scripts/generate.sh (and
roxygen2::roxygenise() for man/ and NAMESPACE).

A construct of the contract this generator does not know is an error, never a guess: when the kernel's contract
starts using one, CI fails here and the generator learns it in the same pull request.
"""
import json
import os
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
# CONTRACT=core|extended picks the document, as in scripts/sync-contract.sh (default core)
CONTRACT = os.environ.get("CONTRACT", "core")
if CONTRACT not in ("core", "extended"):
    print(f"FAIL CONTRACT={CONTRACT}: use core or extended", file=sys.stderr)
    sys.exit(1)
SCHEMA_FILE = f"exponential-{CONTRACT}.openapi.json"
SCHEMA = ROOT / "schema" / SCHEMA_FILE
SOURCE = ROOT / "schema" / "SOURCE.json"
TARGET = ROOT / "R" / "generated.R"
FUNCTIONS = ROOT / "R" / "generated-operations.R"
# The operations whose exported function R/operations.R writes by hand, with documentation grouped by topic
HAND_WRITTEN = {"get_content", "get_content_by_remote_id", "get_location", "resolve_path", "list_children", "search",
                "list_classes", "get_class", "get_version", "get_open_api_document"}
# Prose and validation keywords: the types do not check them (minimum and maximum of a parameter excepted), the API does
DOC_KEYS = {"description", "format", "minimum", "maximum", "deprecated", "example", "examples", "title", "default",
            "pattern", "minLength", "maxLength", "minItems", "maxItems", "uniqueItems", "exclusiveMinimum",
            "exclusiveMaximum", "multipleOf"}
METHODS = ("get", "post", "put", "patch", "delete")
R_RESERVED = {"if", "else", "repeat", "while", "function", "for", "next", "break", "TRUE", "FALSE", "NULL", "Inf",
              "NaN", "NA", "in"}


def fail(message):
    print(f"FAIL {message}", file=sys.stderr)
    sys.exit(1)


def words(name):
    text = re.sub(r"[^A-Za-z0-9]+", " ", name)
    text = re.sub(r"([a-z0-9])([A-Z])", r"\1 \2", text)
    text = re.sub(r"([A-Z]+)([A-Z][a-z])", r"\1 \2", text)
    return [w.lower() for w in text.split()]


def pascal(name):
    return "".join(w[:1].upper() + w[1:] for w in words(name))


def snake(name):
    ident = "_".join(words(name))
    return ident + "_" if ident in R_RESERVED else ident


def check_keys(schema, allowed, where):
    unknown = set(schema) - allowed - DOC_KEYS
    unknown = {k for k in unknown if not k.startswith("x-")}
    if unknown:
        fail(f"{where}: the generator does not know {sorted(unknown)}")


class Contract:
    def __init__(self, document):
        self.document = document
        self.types = {}  # name -> ("object", fields, description) | ("enum", values, description) | ("alias", ir, description)
        components = document.get("components", {})
        self.schemas = components.get("schemas", {})
        self.parameters = components.get("parameters", {})
        for name, schema in self.schemas.items():
            self.component(name, schema)
        self.operations = [self.operation(path, method, op)
                           for path, item in document["paths"].items()
                           for method, op in item.items()]

    def register(self, name, entry):
        if name in self.types:
            if self.types[name] == entry:
                return
            fail(f"two types are named {name}")
        self.types[name] = entry

    def component(self, name, schema):
        if "allOf" in schema:
            check_keys(schema, {"allOf"}, name)
            parts = schema["allOf"]
            if len(parts) != 1 or set(parts[0]) != {"$ref"}:
                fail(f"{name}: allOf is supported with one $ref only")
            self.register(name, ("alias", ("ref", self.ref_name(parts[0]["$ref"])), schema.get("description")))
            return
        ir = self.parse(schema, name)
        if ir != ("ref", name) and ir != ("enum", name):
            self.register(name, ("alias", ir, schema.get("description")))

    def ref_name(self, ref):
        prefix = "#/components/schemas/"
        if not ref.startswith(prefix) or ref[len(prefix):] not in self.schemas:
            fail(f"unknown $ref {ref}")
        return ref[len(prefix):]

    def parse(self, schema, hint):
        """The type of a schema: ("integer"), ("number"), ("boolean"), ("string"), ("datetime"), ("ref", name),
        ("enum", name), ("list", ir), ("map"), ("any") (a JSON value as it is: a oneOf of several shapes, a list of
        several types), ("null", ir)."""
        if "$ref" in schema:
            check_keys(schema, {"$ref"}, hint)
            return ("ref", self.ref_name(schema["$ref"]))
        if "oneOf" in schema:
            check_keys(schema, {"oneOf"}, hint)
            options = schema["oneOf"]
            rest = [o for o in options if o != {"type": "null"}]
            if len(rest) == 1:
                return ("null", self.parse(rest[0], hint))
            # several shapes: the JSON value as it is
            return ("null", ("any",)) if len(rest) < len(options) else ("any",)
        kind = schema.get("type")
        nullable = False
        if isinstance(kind, list):
            nullable = "null" in kind
            kinds = [k for k in kind if k != "null"]
            if len(kinds) != 1:
                # several types: the JSON value as it is
                return ("null", ("any",)) if nullable else ("any",)
            kind = kinds[0]
        if "enum" in schema:
            check_keys(schema, {"type", "enum"}, hint)
            if kind != "string":
                fail(f"{hint}: only string enums are supported")
            values = [v for v in schema["enum"] if v is not None]
            self.register(hint, ("enum", values, schema.get("description")))
            ir = ("enum", hint)
        elif kind in ("integer", "number", "boolean"):
            check_keys(schema, {"type"}, hint)
            ir = (kind,)
        elif kind == "string":
            check_keys(schema, {"type"}, hint)
            ir = ("datetime",) if schema.get("format") == "date-time" else ("string",)
        elif kind == "array":
            check_keys(schema, {"type", "items"}, hint)
            ir = ("list", self.parse(schema["items"], hint + "Item"))
        elif kind == "object":
            check_keys(schema, {"type", "properties", "required", "additionalProperties"}, hint)
            if schema.get("properties"):
                # additionalProperties false, true or a schema: the named properties are described; more keys are
                # allowed by the check of an answer anyway
                self.struct(hint, schema)
                ir = ("ref", hint)
            else:
                # no properties: a map, of any values (true, absent, false) or of typed values (a schema)
                if not isinstance(schema.get("additionalProperties", True), (bool, dict)):
                    fail(f"{hint}: additionalProperties is not supported as {schema['additionalProperties']!r}")
                ir = ("map",)
        else:
            fail(f"{hint}: the type {kind!r} is not supported")
        return ("null", ir) if nullable else ir

    def struct(self, name, schema):
        required = set(schema.get("required", []))
        fields = []
        self.register(name, ("object", fields, schema.get("description")))
        for prop, sub in schema["properties"].items():
            ir = self.parse(sub, name + pascal(prop))
            fields.append({"wire": prop, "ir": ir, "required": prop in required,
                           "description": sub.get("description"), "deprecated": sub.get("deprecated", False)})
        unknown = required - set(schema["properties"])
        if unknown:
            fail(f"{name}: required names unknown properties {sorted(unknown)}")

    def parameter(self, param, op_name):
        component = None
        if "$ref" in param:
            prefix = "#/components/parameters/"
            ref = param["$ref"]
            if not ref.startswith(prefix) or ref[len(prefix):] not in self.parameters:
                fail(f"unknown parameter {ref}")
            component = ref[len(prefix):]
            param = self.parameters[component]
        check_keys(param, {"name", "in", "required", "schema", "style", "explode"}, f"{op_name} parameter")
        where = param["in"]
        if where not in ("path", "query", "header"):
            fail(f"{op_name}: parameters in {where} are not supported")
        hint = component if component else op_name + pascal(param["name"])
        schema = param["schema"]
        ir = self.parse(schema, hint)
        if ir[0] == "list":
            # style form, explode false: the values comma separated
            if where != "query" or param.get("style", "form") != "form" or param.get("explode", True) is not False:
                fail(f"{op_name}: the list parameter {param['name']} is supported as style form, explode false only")
            if ir[1][0] not in ("integer", "number", "boolean", "string", "enum"):
                fail(f"{op_name}: the list parameter {param['name']} has items that are not supported")
            schema = schema["items"]
        elif ir[0] in ("map", "null", "ref", "any"):
            fail(f"{op_name}: the parameter {param['name']} has a type that is not supported")
        return {"wire": param["name"], "name": snake(param["name"]), "in": where,
                "required": where == "path" or param.get("required", False), "ir": ir,
                "minimum": schema.get("minimum"), "maximum": schema.get("maximum"),
                "description": param.get("description")}

    def operation(self, path, method, op):
        if method not in METHODS:
            fail(f"{method.upper()} {path}: the method is not supported")
        check_keys(op, {"operationId", "tags", "summary", "parameters", "requestBody", "responses", "security"}, path)
        op_id = op.get("operationId") or fail(f"{path}: no operationId")
        params = [self.parameter(p, pascal(op_id)) for p in op.get("parameters", [])]
        names = [p["name"] for p in params]
        if len(set(names)) != len(names) or "body" in names or "client" in names:
            fail(f"{op_id}: two parameters have the same R name, or one is named body or client")
        body = None
        if "requestBody" in op:
            request = op["requestBody"]
            check_keys(request, {"required", "content"}, f"{op_id} request body")
            if set(request.get("content", {})) != {"application/json"}:
                fail(f"{op_id}: the request body is supported as application/json only")
            body_ir = self.parse(request["content"]["application/json"]["schema"], pascal(op_id) + "Request")
            if body_ir[0] not in ("ref", "map", "any"):
                fail(f"{op_id}: the request body is supported as an object only")
            body = {"ir": body_ir, "required": request.get("required", False)}
        ok = op["responses"].get("200") or fail(f"{op_id}: no 200 answer")
        content = ok.get("content", {}).get("application/json") or fail(f"{op_id}: the 200 answer is not JSON")
        result = self.parse(content["schema"], pascal(op_id) + "Result")
        segments = []
        for segment in path.strip("/").split("/"):
            match = re.fullmatch(r"\{(.+)\}", segment)
            if match:
                found = [p for p in params if p["in"] == "path" and p["wire"] == match.group(1)]
                if len(found) != 1:
                    fail(f"{op_id}: the path parameter {segment} is not described")
                segments.append(("param", found[0]["name"]))
            elif "{" in segment or "}" in segment:
                fail(f"{op_id}: the path segment {segment} is not supported")
            else:
                segments.append(("literal", segment))
        return {"id": op_id, "method": snake(op_id), "http_method": method.upper(), "path": path,
                "summary": op.get("summary"), "description": op.get("description"), "params": params, "body": body,
                "result": result, "segments": segments}


def r_string(text):
    """An R string literal in ASCII: non-ASCII characters as \\u escapes (CRAN wants ASCII R code)."""
    out = []
    for ch in text:
        code = ord(ch)
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\t":
            out.append("\\t")
        elif code < 32 or code == 127:
            out.append(f"\\x{code:02x}")
        elif code > 0xFFFF:
            out.append(f"\\U{{{code:x}}}")
        elif code > 127:
            out.append(f"\\u{{{code:04x}}}")
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def r_bool(value):
    return "TRUE" if value else "FALSE"


def r_type(ir):
    kind = ir[0]
    if kind in ("integer", "number", "boolean", "string", "datetime", "map", "any"):
        return f'list(kind = "{kind}")'
    if kind in ("ref", "enum"):
        return f'list(kind = "{kind}", name = {r_string(ir[1])})'
    if kind in ("list", "null"):
        return f'list(kind = "{kind}", of = {r_type(ir[1])})'
    fail(f"no R type for {ir}")


def join(items, indent):
    """Items of an R list call, one per line, comma separated."""
    pad = " " * indent
    return ",\n".join(pad + item for item in items)


def generate(contract, source):
    out = [f"# Generated by scripts/generate.py from schema/{SCHEMA_FILE} (schema {source['schemaHash']}).",
           "# Do not edit: change the generator and run scripts/generate.sh.",
           "#",
           "# The contract as data: the schema hash, every schema (exp_schemas()) and every operation (exp_operations()).",
           "# R/client.R makes a call of each operation.",
           "",
           "# The schema hash of the contract this client was generated from (X-Exponential-Schema).",
           f".exp_schema_hash <- {r_string(source['schemaHash'])}",
           "",
           "# Every schema: kind \"object\" (fields in contract order), \"enum\" (values) or \"alias\" (type).",
           "# A type is list(kind = integer|number|boolean|string|datetime|map|any|ref|enum|list|null, name =, of =).",
           ".exp_schemas <- list("]
    entries = []
    for name in sorted(contract.types):
        entry = contract.types[name]
        lines = [f'kind = "{entry[0]}"', f"description = {r_string(entry[2] or '')}"]
        if entry[0] == "object":
            fields = []
            for field in entry[1]:
                parts = [f"name = {r_string(field['wire'])}", f"type = {r_type(field['ir'])}",
                         f"required = {r_bool(field['required'])}", f"deprecated = {r_bool(field['deprecated'])}"]
                if field["description"]:
                    parts.append(f"description = {r_string(field['description'])}")
                fields.append(f"list({', '.join(parts)})")
            lines.append("fields = list(\n" + join(fields, 6) + "\n    )" if fields else "fields = list()")
        elif entry[0] == "enum":
            lines.append(f"values = c({', '.join(r_string(v) for v in entry[1])})")
        else:
            lines.append(f"type = {r_type(entry[1])}")
        entries.append(f"{r_string(name)} = list(\n" + join(lines, 4) + "\n  )")
    out.append(join(entries, 2))
    out.append(")")
    out.append("")
    out.append("# Every operation, in contract order: the function name, the HTTP method, the path segments (a string is")
    out.append("# literal, a list names a parameter), the parameters (required ones are positional, in this order) and the")
    out.append("# request body (JSON; an argument after the parameters when it is required, else the option body).")
    out.append(".exp_operations <- list(")
    ops = []
    for op in contract.operations:
        segs = [r_string(v) if k == "literal" else f"list(param = {r_string(v)})" for k, v in op["segments"]]
        params = []
        for p in op["params"]:
            parts = [f"name = {r_string(p['name'])}", f"wire = {r_string(p['wire'])}", f"location = \"{p['in']}\"",
                     f"required = {r_bool(p['required'])}", f"type = {r_type(p['ir'])}",
                     f"minimum = {p['minimum'] if p['minimum'] is not None else 'NULL'}",
                     f"maximum = {p['maximum'] if p['maximum'] is not None else 'NULL'}"]
            if p["description"]:
                parts.append(f"description = {r_string(p['description'])}")
            params.append(f"list({', '.join(parts)})")
        lines = [f"id = {r_string(op['id'])}", f"method = {r_string(op['method'])}",
                 f"http_method = {r_string(op['http_method'])}", f"path = {r_string(op['path'])}",
                 f"summary = {r_string(op['summary'] or op['id'])}", f"segments = list({', '.join(segs)})",
                 ("params = list(\n" + join(params, 6) + "\n    )") if params else "params = list()"]
        if op["body"]:
            lines.append(f"body = list(required = {r_bool(op['body']['required'])}, type = {r_type(op['body']['ir'])})")
        lines.append(f"result = {r_type(op['result'])}")
        ops.append(f"{r_string(op['method'])} = list(\n" + join(lines, 4) + "\n  )")
    out.append(join(ops, 2))
    out.append(")")
    return "\n".join(out) + "\n"


def doc_text(text):
    """Contract prose as roxygen markdown in ASCII: one paragraph, the characters of Rd and of markdown links escaped."""
    text = " ".join((text or "").split())
    text = text.replace("\u2019", "'").replace("\u2018", "'").replace("\u201c", '"').replace("\u201d", '"')
    text = text.replace("\u2013", "-").replace("\u2014", "-").replace("\u2026", "...").replace("\u00a0", " ")
    text = text.encode("ascii", "replace").decode("ascii")
    for ch in "\\%{}[]`*_<>":
        text = text.replace(ch, "\\" + ch)
    text = text.replace("@", "@@")
    return text


def doc_lines(text, width=110):
    """Lines of a roxygen block for a text: #' and words up to the width."""
    out, line = [], ""
    for word in text.split(" "):
        if line and len(line) + 1 + len(word) > width:
            out.append(line)
            line = word
        else:
            line = f"{line} {word}" if line else word
    if line:
        out.append(line)
    return out


def functions(contract, source):
    """R/generated-operations.R: an exported function with roxygen documentation for every operation that is not
    written by hand in R/operations.R."""
    out = [f"# Generated by scripts/generate.py from schema/{SCHEMA_FILE} (schema {source['schemaHash']}).",
           "# Do not edit: change the generator and run scripts/generate.sh, then roxygen2::roxygenise().",
           "#",
           "# An exported function for every operation of the contract that R/operations.R does not write by hand: each",
           "# is exp_call() with the required parameters (and a required request body) as named arguments; the optional",
           "# parameters (and an optional request body, body =) go in `...` by their snake_case name.",
           ""]
    names = []
    for op in contract.operations:
        if op["method"] in HAND_WRITTEN:
            continue
        fn = "exp_" + op["method"]
        names.append((op["method"], fn))
        required = [p for p in op["params"] if p["required"]]
        optional = [p for p in op["params"] if not p["required"]]
        body = op["body"]
        doc = [doc_text(op["summary"] or op["id"]), ""]
        lead = f"`{op['http_method']} {op['path']}` (`{op['id']}`)."
        description = doc_text(op.get("description"))
        doc += doc_lines(lead + (" " + description if description else ""))
        doc.append("")
        doc.append("@param client An [exp_client()].")
        for p in required:
            what = doc_text(p["description"]) or f"The `{p['wire']}` parameter."
            doc += doc_lines(f"@param {p['name']} {what} (`{p['wire']}`, {p['in']}{', a vector' if p['ir'][0] == 'list' else ''})")
        if body and body["required"]:
            doc += doc_lines("@param body The request body: a named list with the names of the API, sent as JSON.")
        extra = [f"`{p['name']}`" for p in optional]
        if body and not body["required"]:
            extra.append("`body` (the request body: a named list with the names of the API, sent as JSON)")
        if extra:
            doc += doc_lines("@param ... Optional parameters, by their snake_case name: " + ", ".join(extra) + ".")
        else:
            doc.append("@param ... Optional parameters (none in this version of the contract).")
        doc += doc_lines("@return The decoded JSON as a list (JSON `null` is `NULL`), with the answer's [exp_meta()] as "
                         "an attribute. An answer that is not a success signals an [exponentialcms_error].")
        doc.append("@export")
        out += ["#' " + line if line else "#'" for line in doc]
        args = "".join(f", {p['name']}" for p in required) + (", body" if body and body["required"] else "")
        call = "".join(f", {p['name']} = {p['name']}" for p in required) + (", body = body" if body and body["required"] else "")
        out.append(f"{fn} <- function(client{args}, ...) {{")
        out.append(f"  exp_call(client, {r_string(op['method'])}{call}, ...)")
        out.append("}")
        out.append("")
    out.append("# The generated function of each operation, by the operation's function name (R/operations.R adds its own).")
    if names:
        out.append("exp_generated_operation_functions <- c(")
        out.append(",\n".join(f"  {name} = {r_string(fn)}" for name, fn in names))
        out.append(")")
    else:
        out.append("exp_generated_operation_functions <- character()")
    return "\n".join(out) + "\n"


def main():
    document = json.loads(SCHEMA.read_text())
    if not str(document.get("openapi", "")).startswith("3.1"):
        fail("the contract is not OpenAPI 3.1")
    source = json.loads(SOURCE.read_text())
    contract = Contract(document)
    TARGET.write_text(generate(contract, source))
    FUNCTIONS.write_text(functions(contract, source))
    print(f"PASS {len(contract.types)} types, {len(contract.operations)} operations, schema {source['schemaHash']}")


if __name__ == "__main__":
    main()
