//*
//* BNK2STMT Test Case TC03 - Non-numeric Customer Number (RC=8)
//*
//* Pre-condition : None - validation happens before any DB2 call.
//* Expected RC  : 8
//* Validation   : SYSTSPRT contains
//*                "BNKCSTMT: Non-numeric customer number: [ABCDEFGHIJ]"
//*
//BNKST03  JOB 'TC03',NOTIFY=&SYSUID,CLASS=A,MSGCLASS=H,
//          MSGLEVEL=(1,1),REGION=0M
//*
//DELRPT   EXEC PGM=IEFBR14
//STMTRPT  DD  DISP=(MOD,DELETE,DELETE),
//             DSN=BANKZ.TEST.BNK2STMT.TC03,
//             UNIT=SYSALLDA,
//             SPACE=(TRK,0)
//BNKCSTMT EXEC PGM=IKJEFT01,DYNAMNBR=20
//STEPLIB  DD  DISP=SHR,DSN=BANKZ.V0R1M0.LOAD
//         DD  DISP=SHR,DSN=DB2V13.SDSNEXIT
//         DD  DISP=SHR,DSN=DB2V13.SDSNLOAD
//         DD  DISP=SHR,DSN=DBD1.RUNLIB.LOAD
//         DD  DISP=SHR,DSN=CEE.SCEERUN
//         DD  DISP=SHR,DSN=CEE.SCEERUN2
//*
//*  Non-numeric input - should fail IS NOT NUMERIC check
//*
//SYSIN    DD  *
ABCDEFGHIJ
/*
//*
//STMTRPT  DD  DISP=(NEW,CATLG,CATLG),
//             DSN=BANKZ.TEST.BNK2STMT.TC03,
//             UNIT=SYSALLDA,
//             SPACE=(TRK,(5,5),RLSE),
//             DCB=(RECFM=FB,LRECL=80,BLKSIZE=0)
//SYSPRINT DD  SYSOUT=*
//SYSUDUMP DD  SYSOUT=*
//CEEDUMP  DD  SYSOUT=*
//SYSTSPRT DD  SYSOUT=*
//SYSTSIN  DD  *
 DSN SYSTEM(DBD1)
 RUN PROGRAM(BNK2STMT) -
 PLAN(BANKZPLN) -
 LIB('BANKZ.V0R1M0.LOAD')
 END
/*
