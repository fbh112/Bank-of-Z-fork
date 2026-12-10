#!/usr/bin/env bash
# =============================================================================
# test_bnk2stmt_batch.sh
# Unit test driver for BNK2STMT batch program
#
# Prerequisites:
#   - Zowe CLI configured with profile "bankz" (rse-api-for-zowe-cli type)
#   - BNK2STMT loaded into BANKZ.V0R1M0.LOAD
#   - BANKZ.CUSTOMER row exists for customer 0000000001 (CICS)
#   - BANKZ.ACCOUNT has at least one row for customer 0000000001
#   - Customer 9999999999 does NOT exist in BANKZ.CUSTOMER
#   - Test JCL members uploaded to ${ZOWE_JCL_PDS} (default: BANKZ.TEST.JCL)
#
# Environment variables (override with exports before running):
#   ZOWE_PROFILE   - Zowe CLI profile name         (default: bankz)
#   ZOWE_JCL_PDS   - PDS holding the test JCL      (default: BANKZ.TEST.JCL)
#   WAIT_SECONDS   - Seconds to poll for job end    (default: 120)
#
# Usage:
#   bash tests/test_bnk2stmt_batch.sh
#
# Return codes:
#   0 - all tests passed
#   1 - one or more tests failed
# =============================================================================
set -euo pipefail

ZOWE_PROFILE="${ZOWE_PROFILE:-bankz}"
ZOWE_JCL_PDS="${ZOWE_JCL_PDS:-BANKZ.TEST.JCL}"
WAIT_SECONDS="${WAIT_SECONDS:-120}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

PASS=0
FAIL=0

pass() { echo "PASS: $1"; PASS=$((PASS + 1)); }
fail() { echo "FAIL: $1" >&2; FAIL=$((FAIL + 1)); }

# ---------------------------------------------------------------------------
# upload_jcl  <local-file>  <member-name>
# ---------------------------------------------------------------------------
upload_jcl() {
    local local_file="$1"
    local member="$2"
    zowe zos-files upload file-to-data-set \
        "${local_file}" \
        "${ZOWE_JCL_PDS}(${member})" \
        --profile "${ZOWE_PROFILE}" \
        --binary false \
        --record-length 80 >/dev/null
}

# ---------------------------------------------------------------------------
# submit_and_wait  <member-name>
# Submits the JCL member and waits for it to complete.
# Sets JOB_ID and JOB_RC globals.
# ---------------------------------------------------------------------------
submit_and_wait() {
    local member="$1"
    echo "  Submitting ${ZOWE_JCL_PDS}(${member})..."

    local submit_out
    submit_out=$(zowe zos-jobs submit data-set \
        "${ZOWE_JCL_PDS}(${member})" \
        --profile "${ZOWE_PROFILE}" 2>&1)
    JOB_ID=$(echo "${submit_out}" | grep -oE 'JOB[0-9]+' | head -1)

    if [[ -z "${JOB_ID}" ]]; then
        echo "  ERROR: could not parse job ID from submit output:"
        echo "  ${submit_out}"
        JOB_RC=255
        return
    fi
    echo "  Job ID: ${JOB_ID}"

    # Poll until job ends (STATUS != ACTIVE)
    local elapsed=0
    local status="ACTIVE"
    while [[ "${status}" == "ACTIVE" && ${elapsed} -lt ${WAIT_SECONDS} ]]; do
        sleep 5
        elapsed=$((elapsed + 5))
        status=$(zowe zos-jobs view job-status-by-jobid "${JOB_ID}" \
            --profile "${ZOWE_PROFILE}" 2>/dev/null |
            grep -i '"status"' | head -1 |
            grep -oE '"[A-Z]+"' | tail -1 | tr -d '"' || echo "ACTIVE")
    done

    if [[ "${status}" == "ACTIVE" ]]; then
        echo "  TIMEOUT: ${JOB_ID} still active after ${WAIT_SECONDS}s"
        JOB_RC=255
        return
    fi

    # Extract the final return code
    local rc_line
    rc_line=$(zowe zos-jobs view job-status-by-jobid "${JOB_ID}" \
        --profile "${ZOWE_PROFILE}" 2>/dev/null |
        grep -i '"retcode"' | head -1 || true)
    # Typical format: "retcode": "CC 0000"
    JOB_RC=$(echo "${rc_line}" | grep -oE '[0-9]+' | tail -1 || echo "255")
    echo "  ${JOB_ID} ended with RC=${JOB_RC}"
}

# ---------------------------------------------------------------------------
# get_sysout  <job-id>
# Returns the concatenated text of all SYSOUT spools for the job.
# ---------------------------------------------------------------------------
get_sysout() {
    local job_id="$1"
    zowe zos-jobs view all-spool-content "${job_id}" \
        --profile "${ZOWE_PROFILE}" 2>/dev/null || true
}

# ===========================================================================
# TC01 - Happy Path: Valid customer with accounts -> RC=0
# ===========================================================================
run_tc01() {
    echo ""
    echo "=== TC01: Happy path - valid customer 0000000001 ==="
    upload_jcl "${SCRIPT_DIR}/jcl/BNK2STMT_TC01.jcl" "BNKST01"
    submit_and_wait "BNKST01"
    if [[ "${JOB_RC}" -eq 0 ]]; then
        pass "TC01: RC=0 as expected"
    else
        fail "TC01: expected RC=0, got RC=${JOB_RC}"
    fi
}

# ===========================================================================
# TC02 - Customer Not Found -> RC=4
# ===========================================================================
run_tc02() {
    echo ""
    echo "=== TC02: Customer not found (9999999999) -> RC=4 ==="
    upload_jcl "${SCRIPT_DIR}/jcl/BNK2STMT_TC02.jcl" "BNKST02"
    submit_and_wait "BNKST02"
    if [[ "${JOB_RC}" -eq 4 ]]; then
        pass "TC02: RC=4 as expected"
    else
        fail "TC02: expected RC=4, got RC=${JOB_RC}"
    fi

    # Also check that the 'not found' message appears in SYSOUT
    local spool_text
    spool_text=$(get_sysout "${JOB_ID}")
    if echo "${spool_text}" | grep -q "Customer not found"; then
        pass "TC02: 'Customer not found' message in SYSOUT"
    else
        fail "TC02: 'Customer not found' message missing from SYSOUT"
    fi
}

# ===========================================================================
# TC03 - Non-numeric Customer Number -> RC=8
# ===========================================================================
run_tc03() {
    echo ""
    echo "=== TC03: Non-numeric customer number -> RC=8 ==="
    upload_jcl "${SCRIPT_DIR}/jcl/BNK2STMT_TC03.jcl" "BNKST03"
    submit_and_wait "BNKST03"
    if [[ "${JOB_RC}" -eq 8 ]]; then
        pass "TC03: RC=8 as expected"
    else
        fail "TC03: expected RC=8, got RC=${JOB_RC}"
    fi

    local spool_text
    spool_text=$(get_sysout "${JOB_ID}")
    if echo "${spool_text}" | grep -q "Non-numeric customer number"; then
        pass "TC03: 'Non-numeric customer number' message in SYSOUT"
    else
        fail "TC03: 'Non-numeric customer number' message missing from SYSOUT"
    fi
}

# ===========================================================================
# TC04 - Empty SYSIN -> RC=8
# ===========================================================================
run_tc04() {
    echo ""
    echo "=== TC04: Empty SYSIN (DD DUMMY) -> RC=8 ==="
    upload_jcl "${SCRIPT_DIR}/jcl/BNK2STMT_TC04.jcl" "BNKST04"
    submit_and_wait "BNKST04"
    if [[ "${JOB_RC}" -eq 8 ]]; then
        pass "TC04: RC=8 as expected"
    else
        fail "TC04: expected RC=8, got RC=${JOB_RC}"
    fi

    local spool_text
    spool_text=$(get_sysout "${JOB_ID}")
    if echo "${spool_text}" | grep -q "No input record in SYSIN"; then
        pass "TC04: 'No input record in SYSIN' message in SYSOUT"
    else
        fail "TC04: 'No input record in SYSIN' message missing from SYSOUT"
    fi
}

# ===========================================================================
# TC05 - Report Content Verification
# ===========================================================================
run_tc05() {
    echo ""
    echo "=== TC05: Report content verification for customer 0000000001 ==="
    upload_jcl "${SCRIPT_DIR}/jcl/BNK2STMT_TC05.jcl" "BNKST05"
    submit_and_wait "BNKST05"
    if [[ "${JOB_RC}" -ne 0 ]]; then
        fail "TC05: job RC=${JOB_RC}, expected 0 - cannot verify content"
        return
    fi
    pass "TC05: RC=0 as expected"

    local spool_text
    spool_text=$(get_sysout "${JOB_ID}")

    local expected_strings=(
        "BANK OF Z - Detailed Customer Statement"
        "GENERATED ON:"
        "\*\*\* CUSTOMER INFORMATION \*\*\*"
        "CUST-NO"
        "0000000001"
        "NAME"
        "DOB"
        "\*\*\* ACCOUNT INFORMATION \*\*\*"
        "ACC-NO"
        "TYPE"
        "RATE"
        "OPENED"
    )
    for pattern in "${expected_strings[@]}"; do
        if echo "${spool_text}" | grep -qE "${pattern}"; then
            pass "TC05: found '${pattern}' in report"
        else
            fail "TC05: '${pattern}' not found in report"
        fi
    done
}

# ===========================================================================
# TC06 - Null Indicators (account with nullable balance columns)
# ===========================================================================
run_tc06() {
    echo ""
    echo "=== TC06: Null indicator handling -> RC=0 (no abend) ==="
    upload_jcl "${SCRIPT_DIR}/jcl/BNK2STMT_TC06.jcl" "BNKST06"
    submit_and_wait "BNKST06"
    # RC 0 or 4 (customer not found) are both acceptable;
    # what we must NOT see is a non-zero abend code or RC >= 12.
    if [[ "${JOB_RC}" -le 4 ]]; then
        pass "TC06: RC=${JOB_RC} - no abend on null columns"
    else
        fail "TC06: unexpected RC=${JOB_RC} (possible data exception on null columns)"
    fi
}

# ===========================================================================
# Main
# ===========================================================================
echo "========================================================"
echo " BNK2STMT Batch Unit Tests"
echo " Zowe profile : ${ZOWE_PROFILE}"
echo " JCL PDS      : ${ZOWE_JCL_PDS}"
echo "========================================================"

run_tc01
run_tc02
run_tc03
run_tc04
run_tc05
run_tc06

echo ""
echo "========================================================"
echo " Summary: ${PASS} passed, ${FAIL} failed"
echo "========================================================"

[[ "${FAIL}" -eq 0 ]] && exit 0 || exit 1
