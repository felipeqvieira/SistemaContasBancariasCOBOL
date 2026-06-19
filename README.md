# Projeto 6 COBOL - Sistema de Contas Bancárias

Projeto final (Semana 8) desenvolvido para o programa **Acelera Maker / Montreal**. Este repositório contém um sistema BATCH escrito em COBOL estruturado, responsável por processar arquivos de transações bancárias e atualizar os saldos dos clientes diretamente em um banco de dados **DB2**.

Como o ambiente de desenvolvimento e testes local (Emulador Mainframe MVS/TK5) não possui o subsistema DB2 instalado, o desenvolvimento foi dividido em etapas. 
Na pasta `/simulador` encontra-se o código correspondente ao programa que atuou como um **Simulador Lógico**:
- Ele substituiu as tabelas DB2 por arquivos de texto de saída, utilizando a lógica de *Match/Merge* para validar 100% das regras de negócio.
- Uma vez que a lógica do programa foi testada corretamente no TK5, partimos para a próxima etapa, onde os arquivos de saída foram substituídos pela sintaxe nativa do DB2 (`SELECT`, `INSERT`, `UPDATE`).

Na pasta `/evidencias` estão contidos os *prints* capturados a partir da execução do Simulador no ambiente TSO/TK5, comprovando o MAXCC 0000 e demonstrando que as regras de negócio foram tratadas com sucesso pelo código COBOL, conforme requisito exigido no projeto.

## Arquitetura e Fluxo de Processamento
O fluxo segue estritamente o exigido pelos requisitos do projeto:
**Arquivos de entrada -> Ordenação via JCL (SORT) -> Programa COBOL -> Banco de Dados DB2 -> Relatório de Saída**

Os arquivos de entrada (`CLIENTES.TXT` e `TRANSACOES.TXT`) são previamente ordenados pelo `CLI_ID` via script JCL antes da execução do programa principal.

O programa realiza a leitura sequencial e interage com o Banco de Dados DB2 utilizando `EXEC SQL`.

Os layouts dos arquivos de entrada foram externalizados nos copybooks `REGCLI.cpy` e `REGTRANS.cpy`.

## Regras de Negócio 
O código fonte aplica todas as validações estabelecidas no documento de requisitos:

- Rejeita clientes sem nome e evita duplicidade no cadastro (realizando um `UPDATE` caso o DB2 retorne `SQLCODE = 0` no `SELECT`).

- Bloqueia transações com valor zerado.
- Bloqueia tipos de transação inválidos (diferentes de 'C' ou 'D').

- **Saques (D):** Valida se o cliente possui saldo suficiente. Caso contrário, a transação é bloqueada e logada.

- **Depósitos (C):** Sempre permitidos.

- Se uma transação buscar um `CLI_ID` que retorne `SQLCODE = 100` no DB2, ela é barrada.

## Controle de Transações
- O programa possui um contador e dispara um `EXEC SQL COMMIT` a cada 100 registros processados com sucesso.
- Implementação do comando `EXEC SQL WHENEVER SQLERROR` para capturar falhas globais do banco. Em caso de erro fatal (SQLCODE < 0), o programa exibe o código do erro (`PIC -9999`), dispara um `ROLLBACK` e encerra a execução de forma segura (`STOP RUN`).

## Relatórios
Como exigido, o sistema elimina o uso de arquivos de erros puros e direciona a saída para as seguintes estruturas:

1. **Tabela DB2 (`ERROS_PROCESSAMENTO`):** Todos os erros de regra de negócio são inseridos automaticamente no banco com `CURRENT TIMESTAMP`.
2. **Relatório Detalhado (SYSOUT):** Arquivo de saída gerado linha a linha exibindo `Cliente - Operação - Status` (Ex: `00123 - SAQUE - ERRO: SALDO INSUFICIENTE`).
3. **Estatísticas Finais:** Um *display* totalizador no JES Log contendo contadores de leitura, processamento e erros.

> **Decisão sobre ERROS.TXT:** 
> Embora os requisitos sugiram a criação de um arquivo isolado `ERROS.TXT`, a rastreabilidade de falhas foi centralizada na tabela DB2 (`ERROS_PROCESSAMENTO`) para permitir consultas e auditorias via SQL. Para suprir a necessidade de um log em arquivo físico, os erros foram consolidados no Relatório Detalhado (SYSOUT), unificando o status de sucesso e falha da esteira em um único artefato.
