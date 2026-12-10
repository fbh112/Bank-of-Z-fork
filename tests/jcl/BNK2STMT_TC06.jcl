//*
//* BNK2STMT Test Case TC06 - Null Indicators: Account with NULL balances
//*
//* Purpose      : Verify that NULL balance columns (ACCOUNT_INTEREST_RATE,
//*                ACCOUNT_AVAILABLE_BALANCE, ACCOUNT_ACTUAL_BALANCE) are
//*                safely handled - null indicator < 0 forces the value
//*                to zero in FORMAT-ACCOUNT-LINE.
//*
//* Pre-condition : Customer 0000000002 exists and has at least one account
//*                 where ACCOUNT_INTEREST_RATE, ACCOUNT_AVAILABLE_BALANCE,
//*                 or ACCOUNT_ACTUAL_BALANCE is NULL in BANKZ.ACCOUNT.
//*                 If the test DB always stores non-null values, substitute
//*                 another customer whose account has nullable columns.
//* Expected RC  : 0
//* Validation   : Report generates without abend; balance columns show
//*                "          0.00" or "+          0.00" rather than garbage.
//*
//BNKST06  JOB 'TC06',NOTIFY=&SYSUID,CLASS=A,MSGCLASS=H,
//          MSGLEVEL=(1,1),REGION=0M
//*
//DELRPT   EXEC PGM=IEFBR14
//STMTRPT  DD  DISP=(MOD,DELETE,DELETE),
//             DSN=BANKZ.TEST.BNK2STMT.TC06,
//             UNIT=SYSALLDA,
//             SPACE=(TRK,0)
//BNKCSTMT EXEC PGM=IKJEFT01,DYNAMNBR=20
//STEPLIB  DD  DISP=SHR,DSN=BANKZ.V0R1M0.LOAD
//         DD  DISP=SHR,DSN=DB2V13.SDSNEXIT
//         DD  DISP=SHR,DSN=DB2V13.SDSNLOAD
//         DD  DISP=SHR,DSN=DBD1.RUNLIB.LOAD
//         DD  DISP=SHR,DSN=CEE.SCEERUN
//         DD  DISP=SHR,DSN=CEE.SCEERUN2
//SYSIN    DD  *
0000000002
/*
//STMTRPT  DD  DISP=(NEW,CATLG,CATLG),
//             DSN=BANKZ.TEST.BNK2STMT.TC06,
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
