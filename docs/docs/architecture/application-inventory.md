---
layout: default
title: Application Inventory
---

# Application Inventory

This page lists every program in the Bank of Z application with its **type**, **role**, and **dependencies**. It is derived from the sources under `src/base`, the z/OS Connect assets under `src/api`, the build definition in `dbb-app.yaml`, and the runtime definitions in `.setup/zconfig/bank-of-z-definitions.yaml` and `.setup/jcl/ims/Ims-spoc.jcl.j2`.

**Totals:** 47 executable programs (32 CICS COBOL, 11 IMS COBOL, 1 IMS PL/I, 2 batch COBOL, 1 batch PL/I), 3 Java MQ classes, 8 Java IMS classes, 10 BMS source files, 9 IMS DBDs, 8 IMS PSBs, 42 CICS copybooks, and 4 IMS copybooks.

> Legend: **Link** = `EXEC CICS LINK`; **Run** = `EXEC CICS RUN TRANSID` (asynchronous); **DL/I** = IMS database call through `CBLTDLI`/`PLITDLI`; **ABNDPROC** = abend handler, linked from every CICS program on error (not repeated per row).

## 1. Architecture overview

```mermaid
flowchart LR
    UI[Frontend] --> ZC[z/OS Connect APIs]
    ZC -->|COMMAREA| CICS[CICS COBOL programs]
    ZC -->|IMS message| IMS[IMS COBOL / PL/I programs]
    CICS --> DB2[(Db2 BANKZ)]
    IMS --> IMSDB[(IMS DBDs)]
    IMS -->|JNI| JAVA[IMS Java: InsertHist]
    JAVA --> DB2H[(Db2 IMSBANK.HISTORY)]
    MQ[Bank of Q - MQ Java clients] -->|CICS bridge| CICS
    MQ -->|IMS bridge| IMS
    BATCH[Batch statements] --> DB2
    TERM[3270 BMS screens] --> CICS
```

## 2. CICS online programs (`src/base/cics/cobol`)

### 2.1 3270 presentation (BMS) programs

| Program | Type | Trans ID | Role | Dependencies |
|---------|------|----------|------|--------------|
| `BNKMENU` | CICS COBOL, pseudo-conversational | `OMEN` | Main menu; routes the option chosen to the other screen transactions | Mapset `BNK1MAI`; returns to `OCAC`, `OCCA`, `OCCS`, `OCRA`, `ODAC`, `ODCS`, `OTFN`, `OUAC`; ABNDPROC |
| `BNK1CCS` | CICS COBOL, BMS | `OCCS` | Create customer screen | Mapset `BNK1CCM`; Link `CRECUST`; ABNDPROC |
| `BNK1DCS` | CICS COBOL, BMS | `ODCS` | Display, update, and delete customer screen | Mapset `BNK1DCM`; Link `INQCUST`, `UPDCUST`, `DELCUS`; copybooks `INQCUSTZ`, `UPDCUST`, `DELCUS`; ABNDPROC |
| `BNK1CAC` | CICS COBOL, BMS | `OCAC` | Create account screen | Mapset `BNK1CAM`; Link `CREACC`; ABNDPROC |
| `BNK1CCA` | CICS COBOL, BMS | `OCCA` | List the accounts of a customer | Mapset `BNK1ACC`; Link `INQACCCU`; copybook `INQACCCU`; ABNDPROC |
| `BNK1DAC` | CICS COBOL, BMS | `ODAC` | Display and delete account screen | Mapset `BNK1DAM`; Link `INQACC`, `DELACC`; copybook `INQACC`; ABNDPROC |
| `BNK1UAC` | CICS COBOL, BMS | `OUAC` | Update account screen | Mapset `BNK1UAM`; Link `INQACC`, `UPDACC`; ABNDPROC |
| `BNK1CRA` | CICS COBOL, BMS | `OCRA` | Credit and debit (cash in and out) screen | Mapset `BNK1CDM`; Link `DBCRFUN`; ABNDPROC |
| `BNK1TFN` | CICS COBOL, BMS | `OTFN` | Transfer funds between accounts screen | Mapset `BNK1TFM`; Link `XFRFUN`; ABNDPROC |

### 2.2 Business-logic programs (COMMAREA services, exposed through z/OS Connect)

| Program | Type | Role | Dependencies |
|---------|------|------|--------------|
| `CRECUST` | CICS COBOL + Db2 | Create a customer. It takes a named counter for the new customer number and performs an async credit check. It averages the scores, inserts the customer, and writes a `PROCTRAN` record. | Run `OCR1` to `OCR5` (programs `CRDTAGY1` to `CRDTAGY5`) with channel/container `CIPCREDCHANN`; EXEC CICS ENQ/DEQ (named counter); Db2 `CUSTOMER` (insert), `PROCTRAN` (insert), `CONTROL` (update); LE `CEEDAYS`, `CEELOCT`; copybooks `CRECUST`, `CUSTOMER`, `CUSTCTRL`, `PROCTRAN`, `SORTCODE`, `CEEIGZCT`, `ABNDINFO` |
| `CREACC` | CICS COBOL + Db2 | Create an account. It checks the customer exists and the customer's account count. It takes a named counter for the account number, inserts the account, and writes `PROCTRAN`. | Link `INQCUST`, `INQACCCU`; ENQ/DEQ; Db2 `ACCOUNT` (insert), `PROCTRAN` (insert), `CONTROL` (update); copybooks `CREACC`, `ACCOUNT`, `ACCTCTRL`, `CUSTOMER`, `INQACCCU`, `INQCUSTZ`, `PROCTRAN`, `SORTCODE` |
| `INQCUST` | CICS COBOL + Db2 | Inquire on one customer (supports a random-customer request). | Db2 `CUSTOMER` (select); named counter `HBNKCUST` (read); copybooks `CUSTOMER`, `INQCUSTZ`, `SORTCODE` |
| `UPDCUST` | CICS COBOL + Db2 | Update the changeable fields of a customer. | Db2 `CUSTOMER` (select, update); copybooks `CUSTOMER`, `UPDCUST`, `SORTCODE` |
| `DELCUS` | CICS COBOL + Db2 | Delete a customer and all of its accounts, with a `PROCTRAN` delete record for each. | Link `INQCUST`, `INQACCCU`, `DELACC`; Db2 `CUSTOMER` (delete), `PROCTRAN` (insert); copybooks `DELCUS`, `ACCOUNT`, `CUSTOMER`, `INQACCCU`, `INQCUSTZ`, `PROCTRAN`, `SORTCODE` |
| `INQACC` | CICS COBOL + Db2 | Inquire on a single account. | Db2 `ACCOUNT` (cursor `ACC-CURSOR`); NCS account counter definitions; copybooks `INQACC`, `ACCOUNT`, `SORTCODE` |
| `INQACCCU` | CICS COBOL + Db2 | List the accounts of a customer. | Link `INQCUST` (verifies the customer); Db2 `ACCOUNT` (cursor); copybooks `INQACCCU`, `ACCOUNT`, `CUSTOMER`, `INQCUSTZ`, `SORTCODE` |
| `INQACCS` | CICS COBOL + Db2 | List all accounts (maximum 20). | Db2 `ACCOUNT` (cursor `ACC-ALL-CURSOR`); copybooks `INQACCS`, `SORTCODE` |
| `UPDACC` | CICS COBOL + Db2 | Update the non-balance fields of an account. | Db2 `ACCOUNT` (select, update); copybooks `UPDACC`, `ACCOUNT`, `SORTCODE` |
| `DELACC` | CICS COBOL + Db2 | Delete an account and write a `PROCTRAN` record. | Db2 `ACCOUNT` (delete), `PROCTRAN` (insert); copybooks `DELACC`, `ACCOUNT`, `ACCTCTRL`, `PROCTRAN`, `SORTCODE` |
| `DBCRFUN` | CICS COBOL + Db2 | Credit or debit an account (cash payments in and out) and write a `PROCTRAN` record. It is also the target of the MQ CICS bridge. | Db2 `ACCOUNT` (select, update), `PROCTRAN` (insert); SYNCPOINT/ROLLBACK; copybooks `PAYDBCR`, `ACCOUNT`, `PROCTRAN`, `SORTCODE` |
| `XFRFUN` | CICS COBOL + Db2 | Transfer funds between two accounts, with a `PROCTRAN` record. | Db2 `ACCOUNT` (select, update), `PROCTRAN` (insert); SYNCPOINT/ROLLBACK; copybooks `XFRFUN`, `ACCOUNT`, `PROCTRAN`, `SORTCODE` |
| `INQTRANL` | CICS COBOL + Db2 | List the transactions of an account, with date filter and pagination (maximum 100). | Db2 `PROCTRAN` (cursors `TRAN-COUNT-CURSOR`, `TRAN-CURSOR`); copybooks `INQTRANL`, `SORTCODE` |
| `INQTRAND` | CICS COBOL + Db2 | Get one transaction by composite key. | Db2 `PROCTRAN` (cursor `TRAND-CURSOR`); copybooks `INQTRAND`, `SORTCODE` |

### 2.3 Utility and support programs

| Program | Type | Role | Dependencies |
|---------|------|------|--------------|
| `ABNDPROC` | CICS COBOL (`CBL CICS('SP,EDF,DLI')`) | Central abend handler. It writes abend records to a KSDS. | CICS file `ABNDFILE`; copybook `ABNDINFO`; called by every CICS program (Link `WS-ABEND-PGM`) |
| `CRDTAGY1` to `CRDTAGY5` | CICS COBOL (5 identical programs) | Dummy credit agencies. They wait 0 to 3 seconds and return a random score (1 to 999) in a container. | Started as `OCR1` to `OCR5` by `CRECUST`; channel `CIPCREDCHANN` (GET/PUT CONTAINER); copybooks `CUSTOMER`, `SORTCODE`, `ABNDINFO` |
| `GETSCODE` | CICS COBOL | Returns the fixed sort code (`987654`). | Copybooks `GETSCODE`, `SORTCODE`. No static caller in `src/base`. |
| `GETCOMPY` | CICS COBOL | Returns the company name. | Copybook `GETCOMPY`. No static caller in `src/base`. |
| `BANKDATA` | COBOL + Db2, batch (built under `cics/cobol`) | Initialises the test data (customers and accounts). It deletes and re-inserts them and sets the control counters. | Db2 `CUSTOMER`, `ACCOUNT`, `CONTROL` (delete, insert, update); LE `CEEGMT`, `CEEDATM`; copybooks `CUSTOMER`, `ACCTCTRL`, `CUSTCTRL`, `SORTCODE`; parameter `fffffff,ttttttt,ssssss,rrrrrr` |

### 2.4 CICS call graph

```mermaid
flowchart TD
    MENU[BNKMENU OMEN] -->|RETURN TRANSID| S[BNK1xxx screens]
    BNK1CCS --> CRECUST
    BNK1DCS --> INQCUST
    BNK1DCS --> UPDCUST
    BNK1DCS --> DELCUS
    BNK1CAC --> CREACC
    BNK1CCA --> INQACCCU
    BNK1DAC --> INQACC
    BNK1DAC --> DELACC
    BNK1UAC --> INQACC
    BNK1UAC --> UPDACC
    BNK1CRA --> DBCRFUN
    BNK1TFN --> XFRFUN
    CRECUST -.RUN OCR1-5.-> CRDTAGY[CRDTAGY1-5]
    CREACC --> INQCUST
    CREACC --> INQACCCU
    DELCUS --> INQCUST
    DELCUS --> INQACCCU
    DELCUS --> DELACC
    INQACCCU --> INQCUST
```

### 2.5 CICS transactions (from `bank-of-z-definitions.yaml`)

| Transaction | Program | Transaction | Program |
|-------------|---------|-------------|---------|
| `OMEN` | `BNKMENU` | `OCR1` to `OCR5` | `CRDTAGY1` to `CRDTAGY5` |
| `OCCS` | `BNK1CCS` | `OCAC` | `BNK1CAC` |
| `ODCS` | `BNK1DCS` | `OCCA` | `BNK1CCA` |
| `ODAC` | `BNK1DAC` | `OUAC` | `BNK1UAC` |
| `OCRA` | `BNK1CRA` | `OTFN` | `BNK1TFN` |

Business programs have no transaction ID of their own. They are reached by LINK (3270 screens, z/OS Connect, MQ CICS bridge).

## 3. IMS programs (`src/base/ims`)

IMS programs are message-processing programs. They read the input message with `GU` on the I/O PCB and reply with `ISRT`. The `PSB` column gives the PSB they run under.

| Program | Type | IMS transaction | PSB | Role | Dependencies |
|---------|------|-----------------|-----|------|--------------|
| `IBLOGIN` (`ims/pli/IBLOGIN.pli`) | IMS MPP, PL/I (`PLITDLI`) | `IBLOGIN` | `IBLOGIN` (CUSTOMER, R) | Customer login. It validates the password and marks the customer as logged in. | DL/I `GHU` (`REPL` declared) on DBD `CUSTOMER` |
| `IBLOGIN1` | IMS MPP, COBOL | none registered | none defined | COBOL variant of the login. It checks the password, rejects an already-logged-in customer, and updates status and last-login with `REPL`. It is built (`dbb-app.yaml` link-edit with `DLITCBL`) but not registered in `Ims-spoc.jcl.j2`. | DL/I `GHU`, `REPL` on DBD `CUSTOMER` |
| `IBLOGOUT` | IMS MPP, COBOL | `IBLOGOUT` | `IBLOGOUT` (CUSTOMER, R) | Customer logout. It sets the status to logged out. | DL/I `GHU`, `REPL` on DBD `CUSTOMER` |
| `IBGCUDAT` | IMS MPP, COBOL | `IBGCUDAT` | `IBGCUDAT` (CUSTOMER, G) | Get customer data. | DL/I `GU` on DBD `CUSTOMER`; z/OS Connect asset `IBGCUDAT` |
| `IBSCUDAT` | IMS MPP, COBOL | `IBSCUDAT` | `IBSCUDAT` (CUSTOMER, R) | Set (update) customer data. | DL/I `GHU`, `REPL` on DBD `CUSTOMER`; z/OS Connect asset `IBSCUDAT` |
| `IBACSUM` | IMS MPP, COBOL | `IBACSUM` | `IBACSUM` (ACCOUNT, CUSTACCS; G) | Account summary (up to 6 accounts) for a customer. | DL/I `GHU`, `GHN` on DBD `CUSTACCS`; `GHU` on DBD `ACCOUNT`; z/OS Connect asset `IBACSUM` |
| `IBTRAN` | IMS MPP, COBOL, recursive (Java interop, 64-bit bridge) | `IBTRAN` | `IBTRAN` (ACCOUNT R, CUSTACCS G, HISTORY I) | Deposit and withdrawal on an account. It updates the balance (`REPL`) and records the transaction in IMS `HISTORY` and in Db2 through Java. Also the target of the MQ IMS bridge. | DL/I `GHU`, `REPL` on DBD `ACCOUNT`; `ISRT` on DBD `HISTORY`; JNI to `nazare.jmp.controller.InsertHist` (copybook `JNI`); special compile and link options in `dbb-app.yaml` (`libjvm31.x`); z/OS Connect asset `IBTRAN` |
| `LOADCUST` | IMS DL/I batch, COBOL | n/a | `IBLOAD` | Loads DBD `CUSTOMER` from a sequential input file (`CUSTIN` DD). | DL/I `ISRT` |
| `LOADACCT` | IMS DL/I batch, COBOL | n/a | `IBLOAD` | Loads DBD `ACCOUNT`. | DL/I `ISRT` |
| `LOADCUSA` | IMS DL/I batch, COBOL | n/a | `IBLOAD` | Loads DBD `CUSTACCS` (customer-to-account cross-reference). | DL/I `ISRT` |
| `LOADHIST` | IMS DL/I batch, COBOL | n/a | `IBLOAD` | Loads DBD `HISTORY`. | DL/I `ISRT` |
| `LOADTSTA` | IMS DL/I batch, COBOL | n/a | `IBLOAD` | Loads DBD `TSTAT`. | DL/I `ISRT` |

IMS transaction `IBGHIST` runs the Java Message Processing program `QueryTransaction` (class mapping in `CREDFSJVMAP.j2`). It is described in section 5.

### 3.1 IMS databases (DBDs, `src/base/ims/DBD`)

All 9 are HDAM/OSAM databases with a single root segment of the same name. Seed data is in `src/base/ims/LoadData`.

| DBD | Content | Used by |
|-----|---------|---------|
| `CUSTOMER` | Customer root segment | `IBLOGIN`, `IBLOGIN1`, `IBLOGOUT`, `IBGCUDAT`, `IBSCUDAT`, `LOADCUST` |
| `ACCOUNT` | Account | `IBACSUM`, `IBTRAN`, `LOADACCT` |
| `CUSTACCS` | Customer to account cross-reference | `IBACSUM`, `IBTRAN`, `LOADCUSA` |
| `HISTORY` | Transaction history | `IBTRAN`, `LOADHIST` |
| `TSTAT` | Transaction status | `LOADTSTA` |
| `ACCTYPE`, `CUSTTYPE`, `TSTATTYP`, `TTYPE` | Reference or code tables | Included in PSBs `IB` and `IBLOAD` only |

### 3.2 IMS PSBs (`src/base/ims/PSB`)

| PSB | Language | PCBs (PROCOPT) | Used by |
|-----|----------|----------------|---------|
| `IB` | COBOL | All 9 DBDs (AP) | General or administrative; registered as program `IB` |
| `IBLOAD` | COBOL | All 9 DBDs (L) | `LOAD*` programs |
| `IBLOGIN` | PL/I | CUSTOMER (R) | `IBLOGIN` |
| `IBLOGOUT` | COBOL | CUSTOMER (R) | `IBLOGOUT` |
| `IBGCUDAT` | COBOL | CUSTOMER (G) | `IBGCUDAT` |
| `IBSCUDAT` | COBOL | CUSTOMER (R) | `IBSCUDAT` |
| `IBACSUM` | COBOL | ACCOUNT (G), CUSTACCS (G) | `IBACSUM` |
| `IBTRAN` | COBOL | ACCOUNT (R), CUSTACCS (G), HISTORY (I) | `IBTRAN` |

IMS copybooks: `IBTRAN.cpy`, `IBGHIST.cpy`, `IBSHIST.cpy` (input and output message layouts), and `JNI.cpy` (JNI declarations used by `IBTRAN`).

## 4. Batch programs (`src/base/batch`)

| Program | Type | JCL | Role | Dependencies |
|---------|------|-----|------|--------------|
| `BNKSTMTC` | Batch COBOL + Db2 (`CBL SQL`, run under `IKJEFT01`) | `BNKSTMTC.jcl` | Monthly customer statement. `SYSIN` holds `<CustID> <YYYY-MM>`. Output goes to `SYSPRINT` (133-byte report). | Db2 `BANKZ.ACCOUNT`, `BANKZ.PROCTRAN`, `BANKZ.CUSTOMER`; copybook `SORTCODE`; spec in `MonthlyStatementSpecification.md` |
| `BNKSTMTP` | Batch PL/I + Db2 | `BNKSTMTP.jcl` | PL/I implementation of the monthly statement. Input comes from the `DATECARD` and `SORTCODE` DDs. | Db2 `ACCOUNT`, `CUSTOMER`, `PROCTRAN`; `EXEC SQL INCLUDE SQLCA` |
| `BNK2STMT` | Batch COBOL + Db2 | `BNK2STMT.jcl` | Customer statement report written to `STMTRPT` (`BANKZ.V0R1M0.BNKCSTMT.REPORT`). | Db2 `BANKZ.CUSTOMER` (select), `BANKZ.ACCOUNT` (cursor `ACCT-CURSOR`) |

Batch programs are built into the standard `LOAD` library.

## 5. Java components

### 5.1 IMS Java (`src/base/ims/java`, package `nazare.jmp`)

| Class | Role | Dependencies |
|-------|------|--------------|
| `controller.QueryTransaction` | JMP main for IMS transaction `IBGHIST`. It reads `InputMessage` and returns `TranHistoryOutputMessage` with the account's transaction history. | IMS `MessageQueue`/`Application` API (`com.ibm.ims.dli.tm`); `history.TransactionService`; message classes |
| `controller.InsertHist` | Static `InsertHist(ByteBuffer)` method called from `IBTRAN` through JNI. It inserts a history row. | `history.TransactionService`; `com.ibm.jzos.fields` |
| `controller.IMSBankHistory` | Standalone history query (JDBC over SSL). | Db2 `IMSBANK.HISTORY`; JDBC |
| `history.TransactionService` | Db2 access: insert into `IMSBANK.HISTORY` and select the last 50 rows per account. | JDBC to Db2 |
| `history.TransactionDetail` | Transaction data object. | none |
| `message.InputMessage`, `message.TranHistoryOutputMessage`, `message.TranHistoryDetail` | IMS message layouts. | `com.ibm.ims.application.IMSFieldMessage` |

### 5.2 MQ Java (`src/base/mq/java`, package `com.ibm.boq`, the "Bank of Q" client)

| Class | Role | Dependencies |
|-------|------|--------------|
| `TransferMoneyToBOZ` | Entry point. It takes the queue manager, customer, account, and amount, then runs both transfers. | `TransferMoneyToBOZViaCICS`, `TransferMoneyToBOZViaIMS` |
| `TransferMoneyToBOZViaCICS` | Sends a CICS-bridge message to request queue `BOZ.CICS.REQUESTQ`, which calls `DBCRFUN`. It reads the reply from `BOZ.CICS.REPLYQ`. | IBM MQ Jakarta JMS; CICS program `DBCRFUN` (COMMAREA `PAYDBCR`) |
| `TransferMoneyToBOZViaIMS` | Sends a message through the MQ-IMS bridge to `BOZ.IMS.REQUESTQ`, which runs `IBTRAN`. It reads the reply from `BOZ.IMS.REPLYQ`. | IBM MQ Jakarta JMS; IMS transaction `IBTRAN` |

## 6. BMS mapsets (`src/base/cics/bms`)

| Mapset | Used by | Purpose |
|--------|---------|---------|
| `BNK1MAI` | `BNKMENU` | Main menu |
| `BNK1CCM` | `BNK1CCS` | Create customer |
| `BNK1DCM` | `BNK1DCS` | Display, update, and delete customer |
| `BNK1CAM` | `BNK1CAC` | Create account |
| `BNK1ACC` | `BNK1CCA` | Accounts for a customer |
| `BNK1DAM` | `BNK1DAC` | Display and delete account |
| `BNK1UAM` | `BNK1UAC` | Update account |
| `BNK1CDM` | `BNK1CRA` | Credit and debit |
| `BNK1TFM` | `BNK1TFN` | Transfer funds. Source files `BNK1TFM.bms` and `BNK1B2M.bms` both declare mapset `BNK1TFM`. |

## 7. z/OS Connect service mapping (`src/api`)

| Asset (`zosAssets`) | Type | Target | REST operations |
|---------------------|------|--------|-----------------|
| `CRECUST` | `cicsCommarea` | CICS `CRECUST` | `POST /customers` |
| `INQCUST` | `cicsCommarea` | CICS `INQCUST` | `GET /customers/{customerId}` |
| `UPDCUST` | `cicsCommarea` | CICS `UPDCUST` | `PUT /customers/{customerId}` |
| `DELCUS` | `cicsCommarea` | CICS `DELCUS` | `DELETE /customers/{customerId}` |
| `CREACC` | `cicsCommarea` | CICS `CREACC` | `POST /accounts` |
| `INQACC` | `cicsCommarea` | CICS `INQACC` | `GET /accounts/{accountId}`, `GET /accounts/{accountId}/balances` |
| `INQACCS` | `cicsCommarea` | CICS `INQACCS` | `GET /accounts` |
| `INQACCCU` | `cicsCommarea` | CICS `INQACCCU` | `GET /customers/{customerId}/accounts` |
| `UPDACC` | `cicsCommarea` | CICS `UPDACC` | `PUT /accounts/{accountId}` |
| `DELACC` | `cicsCommarea` | CICS `DELACC` | `DELETE /accounts/{accountId}` |
| `DBCRFUN` | `cicsCommarea` | CICS `DBCRFUN` | `POST /accounts/{accountId}/deposit` |
| `XFRFUN` | `cicsCommarea` | CICS `XFRFUN` | `POST /accounts/{accountId}/transfer` |
| `INQTRANL` | `cicsCommarea` | CICS `INQTRANL` | `GET /accounts/{accountId}/transactions` |
| `INQTRAND` | `cicsCommarea` | CICS `INQTRAND` | `GET /accounts/{accountId}/transactions/{transactionId}` |
| `IBGCUDAT` | `imsTransaction` | IMS `IBGCUDAT` | `GET /ims/customers/{customerId}` |
| `IBSCUDAT` | `imsTransaction` | IMS `IBSCUDAT` | `PUT /ims/customers/{customerId}` |
| `IBACSUM` | `imsTransaction` | IMS `IBACSUM` | `GET /ims/customers/{customerId}/accounts`, `GET /ims/accounts/{accountId}` and `.../balances` |
| `IBTRAN` | `imsTransaction` | IMS `IBTRAN` | `POST /ims/accounts/{customerId}/{accountId}/deposit` |

The REST-to-asset mapping above is taken from the `operations/` directory and the asset names. Operation-level details are in the individual operation YAML files.

## 8. Copybooks (`src/base/cics/copy`)

| Group | Copybooks | Used by |
|-------|-----------|---------|
| Service COMMAREAs | `CREACC`, `CRECUST`, `DELACC`, `DELCUS`, `GETCOMPY`, `GETSCODE`, `INQACC`, `INQACCCU`, `INQACCS`, `INQTRAND`, `INQTRANL`, `PAYDBCR`, `UPDACC`, `UPDCUST`, `XFRFUN`, and the `...Z` variants `DELACCZ`, `INQACCCZ`, `INQACCSZ`, `INQACCZ`, `INQCUSTZ`, `PAYDBCRZ` | The service program of the same name, its caller, and z/OS Connect |
| Data records | `ACCOUNT`, `CUSTOMER`, `PROCTRAN` | Account, customer, and processed-transaction layouts |
| Db2 declarations | `ACCDB2`, `CUSTDB2`, `PROCDB2`, `CONTDB2`, `PROCISRT` | Db2 table declarations and insert helpers |
| Control and counters | `ACCTCTRL`, `CUSTCTRL`, `CONTROLI`, `NEWACCNO`, `NEWCUSNO`, `STCUSTNO` | `ACCTCTRL` and `CUSTCTRL` are used by `CREACC`, `CRECUST`, `DELACC`, `BANKDATA`; the others have no copying program in `src/base/cics/cobol` |
| Common | `ABNDINFO` (abend record), `SORTCODE` (constant `987654`), `RESPSTR`, `WAZI` (empty placeholder) | All CICS programs |
| BMS-style symbolic maps | `BANKMAP`, `CUSTMAP`, `BNK1DDM` | Not copied by any program in `src/base/cics/cobol` |

## 9. Cross-reference: shared Db2 tables

| Table | Written by | Read by |
|-------|------------|---------|
| `CUSTOMER` | `CRECUST`, `UPDCUST`, `DELCUS`, `BANKDATA` | `INQCUST`, `BNKSTMTC`, `BNKSTMTP`, `BNK2STMT` |
| `ACCOUNT` | `CREACC`, `UPDACC`, `DELACC`, `DBCRFUN`, `XFRFUN`, `BANKDATA` | `INQACC`, `INQACCCU`, `INQACCS`, statement programs |
| `PROCTRAN` | `CRECUST`, `CREACC`, `DELACC`, `DELCUS`, `DBCRFUN`, `XFRFUN` | `INQTRANL`, `INQTRAND`, `BNKSTMTC`, `BNKSTMTP` |
| `CONTROL` | `CRECUST`, `CREACC`, `BANKDATA` | n/a |
| `IMSBANK.HISTORY` (Db2) | `InsertHist` / `TransactionService` (Java, called from `IBTRAN`) | `QueryTransaction`, `IMSBankHistory` |

## 10. Observations

- **Runtime definitions without source:** `bank-of-z-definitions.yaml` defines CICS programs `BNK1B2B` and `INQACCTY`, but no source for them exists in `src/base`.
- **`IBLOGIN1` is not wired in:** it is built but not registered in IMS (only `IBLOGIN` is). Confirm which login implementation is intended.
- **`GETSCODE` and `GETCOMPY`:** no program in `src/base` links to them. They are called externally.
- **No IMS create, delete, transfer, or transactions routes:** these routes do not exist for the IMS path (see `AGENTS.md`).
- **`BANKDATA` placement:** it is a batch utility but lives in `cics/cobol`, so DBB builds it into `CICSLOAD`.
