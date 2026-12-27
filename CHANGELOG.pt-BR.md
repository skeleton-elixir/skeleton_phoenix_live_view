[English](CHANGELOG.md) | [Português (Brasil)](CHANGELOG.pt-BR.md)

Não lançado
------
#### Documentação
* `@moduledoc`, `@doc`, `@typedoc` e `@spec` nos módulos, com a explicação dos valores do pipeline
* README reescrito: `fallback(socket, error)`, instalação pelo GitHub e exemplos da API atual
* `ex_doc` configurado, com README, CHANGELOG e LICENSE
* Claude Skill em `skills/skeleton-phoenix-live-view-lib`, incluída no pacote
* Documentação em inglês, com versão em português (Brasil) do README, do CHANGELOG e da skill

#### Manutenção
* Dependências do `mix.lock` atualizadas; o projeto volta a compilar no Elixir 1.20
* Ambientes preferidos do Mix em `cli/0`, mantendo compatibilidade com Elixir anterior a 1.15
* `.tool-versions` e `Dockerfile` atualizados
* O tipo de retorno de `is_authenticated/1` passa a ser `as_boolean(term())` (`Boolean.t()` não existe)

Nenhuma mudança de comportamento ou de API pública. Os requisitos de versão para quem usa a biblioteca não mudaram.

1.0.1
------
#### Changes
* Live view fixes

1.0.0
------
#### Changes
* First release.