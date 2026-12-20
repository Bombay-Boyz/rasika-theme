# Tutorial: another language, another tool

Goal: read the Rasika tokens from a program that is not Haskell and not a browser (a mobile app, a Figma plugin, a Rust or Go
tool, a build script). No Haskell toolchain is needed: the generated files are in the repository and the npm package.

## 1. Pick the file

Use [`dtcg/rasika.dark.tokens.json`](../../dtcg/rasika.dark.tokens.json) and [`dtcg/rasika.light.tokens.json`](../../dtcg/rasika.light.tokens.json): the standard
[DTCG](https://www.designtokens.org/) format, one self-contained file per mode. [`docs/dtcg.md`](../dtcg.md) explains what is in them
and what is not (55 text-valued tokens have no DTCG type and are listed under `$extensions."dev.rasika".omitted`). If you need
those, read `tokens/*.json` instead.

## 2. Read it

Every token is an object with `$type` and `$value`. A `$value` that is a string like `"{color.violet}"` is an alias: look up
that dotted path in the same file.

```python
import json
doc = json.load(open("dtcg/rasika.dark.tokens.json"))

def token(path):
    node = doc
    for part in path.split("."):
        node = node[part]
    return node

def resolve(path):
    t = token(path)
    while isinstance(t["$value"], str):          # an alias: "{group.name}"
        t = token(t["$value"][1:-1])
    return t

print(resolve("semantic.focus")["$value"]["hex"])   # a hex colour such as "#9B7BE0"
```

Colours are `{"colorSpace": "srgb", "components": [r, g, b], "hex": "#RRGGBB"}`. Use `hex` if your platform wants bytes; the
components are the same value in [0, 1] with six decimals, and convert back to exactly the same byte.

## 3. Match the behaviour, not only the colours

Colour is half of conformance. A terminal or editor port also has to degrade by meaning (24-bit, 256, 16, none). The exact
escape sequences for every meaning at every depth are in [`docs/generated/ansi-conformance.md`](../generated/ansi-conformance.md): a port is conformant when it
matches that table. Rules of use are in [`docs/integration.md`](../integration.md).

## 4. Validate your reader

[`conformance/validate-dtcg.mjs`](../../conformance/validate-dtcg.mjs) is a 150-line Node program that shares no code with the generator. It is a worked example of
parsing the files, resolving aliases and checking types; port it if you want a conformance test in your own language.

## Not verified

Style Dictionary 5.8.1 reads these files in strict mode and agrees with our own consumer ([`conformance/style-dictionary.mjs`](../../conformance/style-dictionary.mjs)).
Other tools (Tokens Studio, Figma imports and so on) have not been tried. If one rejects the files, that is a bug in this
repository: please report it with the tool and version.
