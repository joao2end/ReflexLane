# Cenários de teste

Um cenário é um roteiro em JSON: monta uma situação no jogo, injeta inputs em tempos fixos e verifica o estado e o log. Ele é escrito **antes** da funcionalidade existir (pelo agente testador) e vira o contrato que a implementação precisa cumprir.

- Roda headless em `scripts/test.ps1` (via `test_scenarios.gd`) e em janela com `scripts/scenario.ps1 -Name <pasta/arquivo> -Watch` para ver acontecendo.
- Arquivos que começam com `_` são ignorados.
- O tempo é simulado em frames de física: resultados são determinísticos com a mesma `seed`.

## Campos

| Campo | Obrigatório | Significado |
| --- | --- | --- |
| `name` | sim | O que o cenário prova, em uma frase. |
| `decisions` | sim | IDs de `docs/decisoes.md` que ele garante. |
| `status` | sim | `active` (precisa passar) ou `pending` (escrito, ainda não exigido). |
| `scene` | sim | Cena carregada. Se não existir, o cenário falha com "cena não existe ainda". |
| `seed` | não | Semente do RNG global (padrão 1). |
| `setup` | não | Dicionário passado para `scenario_setup(setup)` da cena raiz antes de entrar na árvore. |
| `max_seconds` | não | Limite de tempo simulado (padrão 10). |
| `steps` | sim | Lista de passos, ordenada por `t` (segundos). |

## Passos

| `do` | Campos | Efeito |
| --- | --- | --- |
| `press` / `release` | `action` | Segura/solta uma ação do Input Map. |
| `tap` | `action` | Aperta por um frame. |
| `click` | `button` (`right`/`left`), `ground` [x,z], `world` [x,y,z] ou `screen` [x,y] | Clique do mouse; `world` é convertido pela câmera ativa. `ground` (D-117) é o ponto do chão em (x, z): o runner usa `y = get_ground_height(x, z)` da raiz da cena. No Kiting use `ground` (o chão tem relevo; nunca `world` com y = 0). |
| `call` | `node`, `method`, `args` | Chama um método (para preparar estado). |
| `set` | `node`, `prop`, `value` | Altera uma propriedade (aceita caminho `position:x`). |
| `log` | `ev`, `data` | Escreve um marcador no log. |
| `shot` | `name` | Salva screenshot (só em janela, com `-Watch`). |
| `expect` | `node`, `prop` ou `call` (+`args`), `op`, `value`, `tol`, `msg` | Verifica estado. `op`: `== != < <= > >= approx approx_xz`. Arrays de 2/3 números viram Vector2/Vector3. `approx_xz` (D-117) compara só x e z de um Vector3 (posições no chão com relevo); no Kiting, posição usa `approx_xz`. |
| `expect_log` | `cat`, `ev`, `op`, `count` | Verifica quantas vezes um evento apareceu no log desde o início. |

`node` é relativo à raiz da cena (`.` = a própria raiz).

## Regras

- Um cenário por comportamento; nome do arquivo descreve o caso (`fase1_kite_perfeito_bronze.json`).
- Inclua o caso de falha também (ex.: parado perto do inimigo **deve** tomar acerto), senão o teste passa com um jogo que não faz nada.
- Bug corrigido = cenário que reproduz o bug, escrito antes da correção.
