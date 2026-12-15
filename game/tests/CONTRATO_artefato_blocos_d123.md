# Contrato: modelos voando na troca de blocos (D-123)

Escrito pelo agente **testador** antes do codigo (D-018). O implementador nao edita o teste.

Decisao: **D-123** (artefatos de imagem no mundo aberto), D-115 (blocos ativos, `WorldChunks`).

Causa: `physics/common/physics_interpolation=true`. Ao mudar o conjunto de blocos ativos, o buffer de cada `MultiMesh` e reordenado; com a interpolacao ligada cada instancia e desenhada entre a posicao antiga de OUTRA instancia e a nova, e rochas/arvores aparecem voando em chao vazio.

## Exigido

Toda `MultiMeshInstance3D` dentro de `Arena3D` e `Decoracao3D` do `KitingMode` tem `physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF` (logo `is_physics_interpolated()` e falso), no inicio e depois de trocas de blocos (`Blocos.update_focus`). As instancias criadas ao reconstruir camadas tambem. Os atores (heroina, inimigos, projeteis) continuam interpolados.

## Teste (`tests/kiting/test_artefato_blocos_d123.gd`)

Semente 7, `enemies_passive`. Confere as duas camadas no inicio e apos `update_focus(Vector2(40, 40))` e `update_focus(Vector2(-40, 10))`, verificando tambem que `get_active_chunks()` mudou a cada troca.

Rodar: `.\scripts\test.ps1 -Filter test_artefato_blocos_d123`.
