IDENTIFICATION DIVISION.
       PROGRAM-ID. PROJETO6.
       AUTHOR. FELIPE QUARESMA VIEIRA.

       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT ARQ-CLIENTES ASSIGN TO UT-S-CLIENTES.
           SELECT ARQ-TRANSAC  ASSIGN TO UT-S-TRANSAC.
      * ARQUIVO DE SAIDA/RELATORIO DETALHADO
           SELECT ARQ-SAIDA    ASSIGN TO UT-S-SAIDA.

       DATA DIVISION.
       FILE SECTION.
       FD  ARQ-CLIENTES
           LABEL RECORDS ARE STANDARD
           RECORD CONTAINS 44 CHARACTERS
           BLOCK CONTAINS 0 RECORDS.
           COPY REGCLI.

       FD  ARQ-TRANSAC
           LABEL RECORDS ARE STANDARD
           RECORD CONTAINS 20 CHARACTERS
           BLOCK CONTAINS 0 RECORDS.
           COPY REGTRANS.

       FD  ARQ-SAIDA
           LABEL RECORDS ARE OMITTED
           RECORD CONTAINS 80 CHARACTERS
           BLOCK CONTAINS 0 RECORDS.
       01  REG-SAIDA           PIC X(80).

       WORKING-STORAGE SECTION.
           EXEC SQL INCLUDE SQLCA END-EXEC.

      * HOST VARIABLES DB2                         *
           EXEC SQL BEGIN DECLARE SECTION END-EXEC.
       01  DB2-CLIENTES.
           05 HV-CLI-ID        PIC S9(09) COMP.
           05 HV-CLI-NOME      PIC X(30).
      * DECIMAL(9,0) SEM CASAS DECIMAIS
           05 HV-CLI-SALDO     PIC S9(09) COMP-3.
           05 HV-DT-ATUALIZ    PIC X(10).

       01  DB2-TRANSACOES.
           05 HV-TRX-ID        PIC S9(09) COMP.
           05 HV-TRX-CLI-ID    PIC S9(09) COMP.
           05 HV-TRX-TIPO      PIC X(01).
           05 HV-TRX-VALOR     PIC S9(09) COMP-3.
           05 HV-DT-PROC       PIC X(10).

       01  DB2-ERROS.
           05 HV-ERR-CLI-ID    PIC S9(09) COMP.
           05 HV-ERR-DESC      PIC X(100).
           EXEC SQL END DECLARE SECTION END-EXEC.

      * VARIAVEIS DE CONTROLE, ESTATISTICAS E RELATORIOS             *
       01  WS-EOF-CLI          PIC X(01) VALUE 'N'.
       01  WS-EOF-TRX          PIC X(01) VALUE 'N'.
       01  WS-CONT-COMMIT      PIC 9(03) VALUE ZEROS.
       01  WS-TOT-CLI-LIDOS    PIC 9(06) VALUE ZEROS.
       01  WS-TOT-TRX-LIDAS    PIC 9(06) VALUE ZEROS.
       01  WS-TOT-CREDITOS     PIC 9(06) VALUE ZEROS.
       01  WS-TOT-DEBITOS      PIC 9(06) VALUE ZEROS.
       01  WS-TOT-ERROS        PIC 9(06) VALUE ZEROS.

      * SUPORTE PARA SQLCODE DE 4 DIGITOS (EX: -803, -911)
       01  WS-SQLCODE-EDIT     PIC -9999.

       01  WS-LINHA-SAIDA.
           05 FILLER           PIC X(09) VALUE 'CLIENTE: '.
           05 WS-SAIDA-ID      PIC 9(05) VALUE ZEROS.
           05 FILLER           PIC X(03) VALUE ' - '.
           05 WS-SAIDA-OPER    PIC X(15) VALUE SPACES.
           05 FILLER           PIC X(03) VALUE ' - '.
           05 WS-SAIDA-STATUS  PIC X(45) VALUE SPACES.

       PROCEDURE DIVISION.
       0000-PRINCIPAL.

      * TRATAMENTO DE ERROS DB2
           EXEC SQL
               WHENEVER SQLERROR CONTINUE
           END-EXEC.
           EXEC SQL
               WHENEVER SQLWARNING CONTINUE
           END-EXEC.

           PERFORM 1000-INICIALIZAR.
           PERFORM 2000-CARREGA-CLIENTES UNTIL WS-EOF-CLI = 'S'.
           PERFORM 7100-LER-TRANSAC.
           PERFORM 3000-PROCESSA-TRX     UNTIL WS-EOF-TRX = 'S'.
           EXEC SQL COMMIT END-EXEC.
           PERFORM 9000-FINALIZAR.
           STOP RUN.

       1000-INICIALIZAR.
           OPEN INPUT  ARQ-CLIENTES
                       ARQ-TRANSAC.
           OPEN OUTPUT ARQ-SAIDA.
           PERFORM 7000-LER-CLIENTE.

       2000-CARREGA-CLIENTES.
           INITIALIZE WS-LINHA-SAIDA.
           ADD 1 TO WS-TOT-CLI-LIDOS.
           MOVE CLI-ID-ARQ TO WS-SAIDA-ID.

           IF CLI-NOME-ARQ = SPACES
              MOVE 'CADASTRO       ' TO WS-SAIDA-OPER
              MOVE 'ERRO: NOME OBRIGATORIO' TO WS-SAIDA-STATUS
              MOVE 'NOME OBRIGATORIO                   ' TO HV-ERR-DESC
              MOVE CLI-ID-ARQ TO HV-ERR-CLI-ID
              PERFORM 8000-GRAVAR-ERRO
           ELSE
              MOVE CLI-ID-ARQ TO HV-CLI-ID
              EXEC SQL
                  SELECT CLI_ID INTO :HV-CLI-ID
                    FROM CLIENTES WHERE CLI_ID = :HV-CLI-ID
              END-EXEC

              IF SQLCODE = 100
                 MOVE CLI-NOME-ARQ  TO HV-CLI-NOME
                 MOVE CLI-SALDO-ARQ TO HV-CLI-SALDO
                 EXEC SQL
                     INSERT INTO CLIENTES
                            (CLI_ID, CLI_NOME, CLI_SALDO, DT_ATUALIZACAO)
                     VALUES (:HV-CLI-ID, :HV-CLI-NOME, :HV-CLI-SALDO,
                             CURRENT DATE)
                 END-EXEC
                 IF SQLCODE < 0
                    PERFORM 8800-CHECA-SQLCODE
                 ELSE
                    MOVE 'CADASTRO       ' TO WS-SAIDA-OPER
                    MOVE 'SUCESSO: CLIENTE INCLUIDO' TO WS-SAIDA-STATUS
                    PERFORM 8500-CHECA-COMMIT
                    PERFORM 8100-GRAVAR-SAIDA
                 END-IF
              ELSE
                 IF SQLCODE = 0
                    MOVE CLI-NOME-ARQ  TO HV-CLI-NOME
                    MOVE CLI-SALDO-ARQ TO HV-CLI-SALDO
                    EXEC SQL
                        UPDATE CLIENTES
                           SET CLI_NOME  = :HV-CLI-NOME,
                               CLI_SALDO = :HV-CLI-SALDO,
                               DT_ATUALIZACAO = CURRENT DATE
                         WHERE CLI_ID    = :HV-CLI-ID
                    END-EXEC
                    IF SQLCODE < 0
                       PERFORM 8800-CHECA-SQLCODE
                    ELSE
                       MOVE 'ATUALIZACAO    ' TO WS-SAIDA-OPER
                       MOVE 'SUCESSO: CLIENTE EXISTENTE ATUALIZADO'
                         TO WS-SAIDA-STATUS
                       PERFORM 8500-CHECA-COMMIT
                       PERFORM 8100-GRAVAR-SAIDA
                    END-IF
                 ELSE
      * SQLCODE NEGATIVO NO PROPRIO SELECT DE EXISTENCIA
                    PERFORM 8800-CHECA-SQLCODE
                 END-IF
              END-IF
           END-IF.
           PERFORM 7000-LER-CLIENTE.

       3000-PROCESSA-TRX.
           INITIALIZE WS-LINHA-SAIDA.
           ADD 1 TO WS-TOT-TRX-LIDAS.
           MOVE TRX-CLI-ID-ARQ TO WS-SAIDA-ID.

           IF TRX-VALOR-ARQ = ZEROS
              MOVE 'TRANSACAO      ' TO WS-SAIDA-OPER
              MOVE 'ERRO: VALOR DE TRANSACAO ZERADO' TO WS-SAIDA-STATUS
              MOVE 'VALOR DE TRANSACAO INVALIDO        ' TO HV-ERR-DESC
              MOVE TRX-CLI-ID-ARQ TO HV-ERR-CLI-ID
              PERFORM 8000-GRAVAR-ERRO
           ELSE
              IF TRX-TIPO-ARQ NOT = 'C' AND TRX-TIPO-ARQ NOT = 'D'
                 MOVE 'TRANSACAO      ' TO WS-SAIDA-OPER
                 MOVE 'ERRO: TIPO DE TRANSACAO INVALIDO'
                   TO WS-SAIDA-STATUS
                 MOVE 'TIPO DE TRANSACAO INVALIDO         '
                   TO HV-ERR-DESC
                 MOVE TRX-CLI-ID-ARQ TO HV-ERR-CLI-ID
                 PERFORM 8000-GRAVAR-ERRO
              ELSE
                 PERFORM 3100-VERIFICA-CLIENTE.
           PERFORM 7100-LER-TRANSAC.

       3100-VERIFICA-CLIENTE.
           MOVE TRX-CLI-ID-ARQ TO HV-CLI-ID.
           EXEC SQL
               SELECT CLI_SALDO INTO :HV-CLI-SALDO
                 FROM CLIENTES WHERE CLI_ID = :HV-CLI-ID
           END-EXEC.

           IF SQLCODE = 100
              MOVE 'TRANSACAO      ' TO WS-SAIDA-OPER
              MOVE 'ERRO: CLIENTE NAO ENCONTRADO' TO WS-SAIDA-STATUS
              MOVE 'CLIENTE NAO ENCONTRADO             ' TO HV-ERR-DESC
              MOVE TRX-CLI-ID-ARQ TO HV-ERR-CLI-ID
              PERFORM 8000-GRAVAR-ERRO
           ELSE
              IF SQLCODE < 0
                 PERFORM 8800-CHECA-SQLCODE
              ELSE
                 IF TRX-TIPO-ARQ = 'D'
                    PERFORM 3200-PROCESSA-DEBITO
                 ELSE
                    PERFORM 3300-PROCESSA-CREDITO
                 END-IF
              END-IF.

       3200-PROCESSA-DEBITO.
           IF HV-CLI-SALDO < TRX-VALOR-ARQ
              MOVE 'SAQUE          ' TO WS-SAIDA-OPER
              MOVE 'ERRO: SALDO INSUFICIENTE' TO WS-SAIDA-STATUS
              MOVE 'SALDO INSUFICIENTE                 ' TO HV-ERR-DESC
              MOVE TRX-CLI-ID-ARQ TO HV-ERR-CLI-ID
              PERFORM 8000-GRAVAR-ERRO
           ELSE
              SUBTRACT TRX-VALOR-ARQ FROM HV-CLI-SALDO
              ADD 1 TO WS-TOT-DEBITOS
              MOVE 'SAQUE          ' TO WS-SAIDA-OPER
              MOVE 'SUCESSO: DEBITO PROCESSADO' TO WS-SAIDA-STATUS
              PERFORM 3400-ATUALIZA-DB.

       3300-PROCESSA-CREDITO.
           ADD TRX-VALOR-ARQ TO HV-CLI-SALDO.
           ADD 1 TO WS-TOT-CREDITOS.
           MOVE 'DEPOSITO       ' TO WS-SAIDA-OPER
           MOVE 'SUCESSO: CREDITO PROCESSADO' TO WS-SAIDA-STATUS
           PERFORM 3400-ATUALIZA-DB.

       3400-ATUALIZA-DB.
           EXEC SQL
               UPDATE CLIENTES
                  SET CLI_SALDO = :HV-CLI-SALDO,
                      DT_ATUALIZACAO = CURRENT DATE
                WHERE CLI_ID = :HV-CLI-ID
           END-EXEC.

           IF SQLCODE < 0
              PERFORM 8800-CHECA-SQLCODE
           ELSE
              MOVE TRX-ID-ARQ    TO HV-TRX-ID
              MOVE TRX-TIPO-ARQ  TO HV-TRX-TIPO
              MOVE TRX-VALOR-ARQ TO HV-TRX-VALOR
              EXEC SQL
                  INSERT INTO TRANSACOES
                         (TRX_ID, CLI_ID, TRX_TIPO, TRX_VALOR,
                          DT_PROCESSAMENTO)
                  VALUES (:HV-TRX-ID, :HV-CLI-ID, :HV-TRX-TIPO,
                          :HV-TRX-VALOR, CURRENT DATE)
              END-EXEC
              IF SQLCODE < 0
                 PERFORM 8800-CHECA-SQLCODE
              ELSE
                 PERFORM 8100-GRAVAR-SAIDA
                 PERFORM 8500-CHECA-COMMIT
              END-IF
           END-IF.

       7000-LER-CLIENTE.
           READ ARQ-CLIENTES AT END MOVE 'S' TO WS-EOF-CLI.

       7100-LER-TRANSAC.
           READ ARQ-TRANSAC AT END MOVE 'S' TO WS-EOF-TRX.

       8000-GRAVAR-ERRO.
           ADD 1 TO WS-TOT-ERROS.
           EXEC SQL
               INSERT INTO ERROS_PROCESSAMENTO
                      (CLI_ID, DESCRICAO_ERRO, DT_OCORRENCIA)
               VALUES (:HV-ERR-CLI-ID, :HV-ERR-DESC, CURRENT TIMESTAMP)
           END-EXEC.
           IF SQLCODE < 0
              PERFORM 8800-CHECA-SQLCODE
           ELSE
              PERFORM 8100-GRAVAR-SAIDA.

       8100-GRAVAR-SAIDA.
           WRITE REG-SAIDA FROM WS-LINHA-SAIDA.

       8500-CHECA-COMMIT.
           ADD 1 TO WS-CONT-COMMIT.
           IF WS-CONT-COMMIT = 100
              EXEC SQL COMMIT END-EXEC
              MOVE ZEROS TO WS-CONT-COMMIT.

       8800-CHECA-SQLCODE.
      * CHAMADO APENAS QUANDO SQLCODE < 0
           MOVE SQLCODE TO WS-SQLCODE-EDIT.
           DISPLAY 'ERRO FATAL DE BANCO DE DADOS. SQLCODE: '
                   WS-SQLCODE-EDIT.
           EVALUATE WS-SQLCODE-EDIT
               WHEN -803
                   DISPLAY 'CHAVE DUPLICADA (-803)'
               WHEN -305
                   DISPLAY 'VALOR NULO INESPERADO (-305)'
               WHEN -911
                   DISPLAY 'DEADLOCK/TIMEOUT - ROLLBACK FORCADO (-911)'
               WHEN -913
                   DISPLAY 'RECURSO INDISPONIVEL (-913)'
               WHEN OTHER
                   DISPLAY 'SQLCODE NAO MAPEADO EXPLICITAMENTE'
           END-EVALUATE.
           EXEC SQL ROLLBACK END-EXEC.
           CLOSE ARQ-CLIENTES ARQ-TRANSAC ARQ-SAIDA.
           DISPLAY 'PROCESSAMENTO ABORTADO POR ERRO DE BANCO DE DADOS'.
           STOP RUN.

       9000-FINALIZAR.
           CLOSE ARQ-CLIENTES
                 ARQ-TRANSAC
                 ARQ-SAIDA.
           DISPLAY '****************************************'.
           DISPLAY 'ESTATISTICAS DE PROCESSAMENTO           '.
           DISPLAY '****************************************'.
           DISPLAY 'CLIENTES PROCESSADOS.....: ' WS-TOT-CLI-LIDOS.
           DISPLAY 'TRANSACOES PROCESSADAS...: ' WS-TOT-TRX-LIDAS.
           DISPLAY 'CREDITOS PROCESSADOS.....: ' WS-TOT-CREDITOS.
           DISPLAY 'DEBITOS PROCESSADOS......: ' WS-TOT-DEBITOS.
           DISPLAY 'ERROS ENCONTRADOS........: ' WS-TOT-ERROS.
           DISPLAY 'FIM DO PROCESSAMENTO                    '.