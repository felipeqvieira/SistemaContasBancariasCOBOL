//HERC01XX JOB (COBOL),' ',CLASS=A,MSGCLASS=H,                          
//             REGION=8M,TIME=1440,                                     
//             MSGLEVEL=(1,1),NOTIFY=HERC01                             
//* ORDENAR ARQUIVOS DE ENTRADA                                * 
//SORTCLI  EXEC PGM=SORT                                                
//SORTLIB  DD DSN=SYS1.SORTLIB,DISP=SHR                                 
//SYSOUT   DD SYSOUT=*                                                  
//SORTIN   DD DSN=HERC01.ARQ.CLIENTES,DISP=SHR                          
//SORTOUT  DD DSN=&&ORDCLI,DISP=(NEW,PASS),                             
//             UNIT=SYSDA,SPACE=(TRK,(2,2)),                            
//             DCB=(RECFM=FB,LRECL=44,BLKSIZE=440)                      
//SYSIN    DD *                                                         
  SORT FIELDS=(1,5,CH,A)                                                
/*                                                                      
//SORTTRX  EXEC PGM=SORT,COND=(0,NE,SORTCLI)                            
//SORTLIB  DD DSN=SYS1.SORTLIB,DISP=SHR                                 
//SYSOUT   DD SYSOUT=*                                                  
//SORTIN   DD DSN=HERC01.ARQ.TRANSAC,DISP=SHR                           
//SORTOUT  DD DSN=&&ORDTRX,DISP=(NEW,PASS),                             
//             UNIT=SYSDA,SPACE=(TRK,(2,2)),                            
//             DCB=(RECFM=FB,LRECL=20,BLKSIZE=200)                      
//SYSIN    DD *                                                         
  SORT FIELDS=(1,5,CH,A)                                                
/*                                                                       
//* EXECUTAR PROGRAMA COM ARQUIVO DE SAIDA LOG DETALHADO              *  
//EXECUTA  EXEC PGM=PROJETO6,COND=(0,NE,SORTTRX)                        
//STEPLIB  DD DSN=HERC01.PRIVLIB.LOAD,DISP=SHR                          
//CLIENTES DD DSN=&&ORDCLI,DISP=(OLD,DELETE)                            
//TRANSAC  DD DSN=&&ORDTRX,DISP=(OLD,DELETE)                            
//SAIDA    DD SYSOUT=*                                                  
//SYSPRINT DD SYSOUT=*                                                  
//SYSOUT   DD SYSOUT=*        