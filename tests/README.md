# Tests

They run the addon's files in a simulated client, without the game. From the repository root:

```sh
lua tests/run_tests.lua
lua tests/run_tests.lua -p TestShields
```

Use Lua 5.1, the version that the game uses. GitHub runs the tests after every push.

| File | What it has |
|---|---|
| `*_spec.lua` | The tests. New files have to be added to the list in `run_tests.lua`. |
| `support/client.lua` | The simulated client: the game's functions, unit frames, saved settings |
| `support/widgets.lua` | Frames, textures and menus, with correct positions |
| `lib/luaunit.lua` | [LuaUnit](https://github.com/bluebird75/luaunit) 3.4 (BSD license) |

The simulated client is strict on purpose:

- Frames only have methods that exist in the game. Look a method up in Blizzard's source before adding it.
- With `client.inCombat = true`, health and shields are secret. Calculating with them or comparing them raises an error.

Break the code once to see a new test fail. A test that can't fail is worth nothing.
