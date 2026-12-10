//*
//* BNK2STMT Test Case TC05 - Report Content Verification
//*
//* Purpose      : Submit a valid customer and then use IEBGENER to
//*                copy the report to SYSOUT so it appears in the job
//*                log for automated grep-based content checks.
//*
//* Pre-condition : Customer 0000000001 exists with at least one account.
//* Expected RC  : 0 for step BNKCSTMT; 0 for step VERIFY.
//* Validation   : VERIFY SYSOUT must contain all of:
//*                  "BANK OF Z - Detailed Customer Statement"
//*                  "GENERATED ON:"
//*                  "*** CUSTOMER INFORMATION ***"
//*                  "CUST-NO : 0000000001"
//*                  "NAME    :"
//*                  "DOB     :"
//*                  "*** ACCOUNT INFORMATION ***"
//*                  "ACC-NO"
//*
//BNKST05  JOB 'TC05',NOTIFY=&SYSUID,CLASS=A,MSGCLASS=H,
//          MSGLEVEL=(1,1),REGION=0M
//*
//DELRPT   EXEC PGM=IEFBR14
//STMTRPT  DD  DISP=(MOD,DELETE,DELETE),
//             DSN=BANKZ.TEST.BNK2STMT.TC05,
//             UNIT=SYSALLDA,
//             SPACE=(TRK,0)
//*
//* Step 1: Run BNK2STMT and produce the report dataset
//*
//BNKCSTMT EXEC PGM=IKJEFT01,DYNAMNBR=20
//STEPLIB  DD  DISP=SHR,DSN=BANKZ.V0R1M0.LOAD
//         DD  DISP=SHR,DSN=DB2V13.SDSNEXIT
//         DD  DISP=SHR,DSN=DB2V13.SDSNLOAD
//         DD  DISP=SHR,DSN=DBD1.RUNLIB.LOAD
//         DD  DISP=SHR,DSN=CEE.SCEERUN
//         DD  DISP=SHR,DSN=CEE.SCEERUN2
//SYSIN    DD  *
0000000001
/*
//STMTRPT  DD  DISP=(NEW,CATLG,CATLG),
//             DSN=BANKZ.TEST.BNK2STMT.TC05,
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
//*
//* Step 2: Echo the report to SYSOUT for automated content inspection
//*
//VERIFY   EXEC PGM=IEBGENER,COND=(0,NE,BNKCSTMT)
//SYSPRINT DD  SYSOUT=*
//SYSIN    DD  DUMMY
//SYSUT1   DD  DISP=SHR,DSN=BANKZ.TEST.BNK2STMT.TC05
//SYSUT2   DD  SYSOUT=*
