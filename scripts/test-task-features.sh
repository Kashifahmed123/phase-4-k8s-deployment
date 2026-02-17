#!/bin/bash

# Phase III Task Management Feature Verification
# Tests task CRUD operations in Kubernetes deployment

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Phase III: Task Management Verification${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

NAMESPACE="todo-app"
TEST_RESULTS=()
BASE_URL="${1:-http://localhost:3000}"

# Function to record test result
record_test() {
    if [ $1 -eq 0 ]; then
        echo -e "${GREEN}✓ $2${NC}"
        TEST_RESULTS+=("PASS: $2")
    else
        echo -e "${RED}✗ $2${NC}"
        TEST_RESULTS+=("FAIL: $2")
    fi
}

# Generate random test user
TEST_EMAIL="tasktest-$(date +%s)@example.com"
TEST_PASSWORD="TestPass123!"
TEST_NAME="Task Test User"

echo "Test Configuration:"
echo "  Base URL: ${BASE_URL}"
echo "  Test Email: ${TEST_EMAIL}"
echo ""

# Setup: Register and login
echo -e "${BLUE}Setup: Creating Test User${NC}"
REGISTER_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/register" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\",\"name\":\"${TEST_NAME}\"}" \
    2>/dev/null || echo "")

LOGIN_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\"}" \
    -c /tmp/task_cookies.txt \
    2>/dev/null || echo "")

TOKEN=$(echo "${LOGIN_RESPONSE}" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)

if [ -z "${TOKEN}" ]; then
    echo -e "${YELLOW}⚠ No token found, using cookie-based auth${NC}"
    AUTH_HEADER=""
else
    echo -e "${GREEN}✓ User authenticated (token: ${TOKEN:0:20}...)${NC}"
    AUTH_HEADER="-H \"Authorization: Bearer ${TOKEN}\""
fi
echo ""

# Test 1: Create a task
echo -e "${BLUE}Test 1: Create Task${NC}"
CREATE_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/tasks" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/task_cookies.txt \
    -d '{"title":"Test Task 1","description":"This is a test task","priority":"high","status":"pending"}' \
    2>/dev/null || echo "")

TASK_ID=$(echo "${CREATE_RESPONSE}" | grep -o '"id":"[^"]*"' | head -1 | cut -d'"' -f4)

if [ ! -z "${TASK_ID}" ]; then
    record_test 0 "Task creation successful (ID: ${TASK_ID})"
    echo "Response: ${CREATE_RESPONSE}"
else
    record_test 1 "Task creation failed"
    echo "Response: ${CREATE_RESPONSE}"
fi
echo ""

# Test 2: Get all tasks
echo -e "${BLUE}Test 2: Get All Tasks${NC}"
GET_ALL_RESPONSE=$(curl -s "${BASE_URL}/api/tasks" \
    ${AUTH_HEADER} \
    -b /tmp/task_cookies.txt \
    2>/dev/null || echo "")

if echo "${GET_ALL_RESPONSE}" | grep -q "Test Task 1"; then
    record_test 0 "Get all tasks successful"
    TASK_COUNT=$(echo "${GET_ALL_RESPONSE}" | grep -o '"id"' | wc -l)
    echo "Found ${TASK_COUNT} task(s)"
else
    record_test 1 "Get all tasks failed"
    echo "Response: ${GET_ALL_RESPONSE}"
fi
echo ""

# Test 3: Get specific task
echo -e "${BLUE}Test 3: Get Specific Task${NC}"
if [ ! -z "${TASK_ID}" ]; then
    GET_ONE_RESPONSE=$(curl -s "${BASE_URL}/api/tasks/${TASK_ID}" \
        ${AUTH_HEADER} \
        -b /tmp/task_cookies.txt \
        2>/dev/null || echo "")

    if echo "${GET_ONE_RESPONSE}" | grep -q "${TASK_ID}"; then
        record_test 0 "Get specific task successful"
        echo "Response: ${GET_ONE_RESPONSE}"
    else
        record_test 1 "Get specific task failed"
        echo "Response: ${GET_ONE_RESPONSE}"
    fi
else
    record_test 1 "Get specific task skipped (no task ID)"
fi
echo ""

# Test 4: Update task
echo -e "${BLUE}Test 4: Update Task${NC}"
if [ ! -z "${TASK_ID}" ]; then
    UPDATE_RESPONSE=$(curl -s -X PUT "${BASE_URL}/api/tasks/${TASK_ID}" \
        -H "Content-Type: application/json" \
        ${AUTH_HEADER} \
        -b /tmp/task_cookies.txt \
        -d '{"title":"Updated Test Task","description":"This task has been updated","status":"in_progress"}' \
        2>/dev/null || echo "")

    if echo "${UPDATE_RESPONSE}" | grep -q "Updated Test Task"; then
        record_test 0 "Task update successful"
        echo "Response: ${UPDATE_RESPONSE}"
    else
        record_test 1 "Task update failed"
        echo "Response: ${UPDATE_RESPONSE}"
    fi
else
    record_test 1 "Task update skipped (no task ID)"
fi
echo ""

# Test 5: Create multiple tasks
echo -e "${BLUE}Test 5: Create Multiple Tasks${NC}"
TASK_IDS=()

for i in {2..4}; do
    CREATE_MULTI=$(curl -s -X POST "${BASE_URL}/api/tasks" \
        -H "Content-Type: application/json" \
        ${AUTH_HEADER} \
        -b /tmp/task_cookies.txt \
        -d "{\"title\":\"Test Task ${i}\",\"description\":\"Task number ${i}\",\"priority\":\"medium\"}" \
        2>/dev/null || echo "")

    MULTI_ID=$(echo "${CREATE_MULTI}" | grep -o '"id":"[^"]*"' | head -1 | cut -d'"' -f4)
    if [ ! -z "${MULTI_ID}" ]; then
        TASK_IDS+=("${MULTI_ID}")
    fi
done

if [ ${#TASK_IDS[@]} -eq 3 ]; then
    record_test 0 "Multiple task creation successful (${#TASK_IDS[@]} tasks)"
else
    record_test 1 "Multiple task creation failed (only ${#TASK_IDS[@]} tasks created)"
fi
echo ""

# Test 6: Filter tasks by status
echo -e "${BLUE}Test 6: Filter Tasks by Status${NC}"
FILTER_RESPONSE=$(curl -s "${BASE_URL}/api/tasks?status=in_progress" \
    ${AUTH_HEADER} \
    -b /tmp/task_cookies.txt \
    2>/dev/null || echo "")

if echo "${FILTER_RESPONSE}" | grep -q "in_progress"; then
    record_test 0 "Task filtering by status successful"
    FILTERED_COUNT=$(echo "${FILTER_RESPONSE}" | grep -o '"id"' | wc -l)
    echo "Found ${FILTERED_COUNT} task(s) with status 'in_progress'"
else
    record_test 1 "Task filtering by status failed"
    echo "Response: ${FILTER_RESPONSE}"
fi
echo ""

# Test 7: Mark task as complete
echo -e "${BLUE}Test 7: Mark Task as Complete${NC}"
if [ ! -z "${TASK_ID}" ]; then
    COMPLETE_RESPONSE=$(curl -s -X PUT "${BASE_URL}/api/tasks/${TASK_ID}" \
        -H "Content-Type: application/json" \
        ${AUTH_HEADER} \
        -b /tmp/task_cookies.txt \
        -d '{"status":"completed"}' \
        2>/dev/null || echo "")

    if echo "${COMPLETE_RESPONSE}" | grep -q "completed"; then
        record_test 0 "Task completion successful"
        echo "Response: ${COMPLETE_RESPONSE}"
    else
        record_test 1 "Task completion failed"
        echo "Response: ${COMPLETE_RESPONSE}"
    fi
else
    record_test 1 "Task completion skipped (no task ID)"
fi
echo ""

# Test 8: Delete task
echo -e "${BLUE}Test 8: Delete Task${NC}"
if [ ${#TASK_IDS[@]} -gt 0 ]; then
    DELETE_ID="${TASK_IDS[0]}"
    DELETE_RESPONSE=$(curl -s -X DELETE "${BASE_URL}/api/tasks/${DELETE_ID}" \
        ${AUTH_HEADER} \
        -b /tmp/task_cookies.txt \
        2>/dev/null || echo "")

    # Verify deletion
    VERIFY_DELETE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/tasks/${DELETE_ID}" \
        ${AUTH_HEADER} \
        -b /tmp/task_cookies.txt \
        2>/dev/null || echo "000")

    HTTP_CODE=$(echo "${VERIFY_DELETE}" | tail -n1)

    if [ "${HTTP_CODE}" = "404" ]; then
        record_test 0 "Task deletion successful"
        echo "Task ${DELETE_ID} successfully deleted"
    else
        record_test 1 "Task deletion failed (HTTP ${HTTP_CODE})"
    fi
else
    record_test 1 "Task deletion skipped (no task IDs)"
fi
echo ""

# Test 9: Task validation (invalid data)
echo -e "${BLUE}Test 9: Task Validation (Invalid Data)${NC}"
INVALID_RESPONSE=$(curl -s -w "\n%{http_code}" -X POST "${BASE_URL}/api/tasks" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/task_cookies.txt \
    -d '{"title":"","description":"No title"}' \
    2>/dev/null || echo "000")

HTTP_CODE=$(echo "${INVALID_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "400" ] || [ "${HTTP_CODE}" = "422" ]; then
    record_test 0 "Task validation working correctly"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Task validation not working (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 10: Task persistence
echo -e "${BLUE}Test 10: Task Persistence${NC}"
# Get all tasks again to verify they persist
PERSIST_RESPONSE=$(curl -s "${BASE_URL}/api/tasks" \
    ${AUTH_HEADER} \
    -b /tmp/task_cookies.txt \
    2>/dev/null || echo "")

PERSIST_COUNT=$(echo "${PERSIST_RESPONSE}" | grep -o '"id"' | wc -l)

if [ ${PERSIST_COUNT} -ge 3 ]; then
    record_test 0 "Tasks persist correctly (${PERSIST_COUNT} tasks found)"
else
    record_test 1 "Task persistence issue (only ${PERSIST_COUNT} tasks found)"
fi
echo ""

# Cleanup
rm -f /tmp/task_cookies.txt 2>/dev/null || true

# Test Summary
echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Test Summary${NC}"
echo -e "${BLUE}========================================${NC}"
echo ""

PASS_COUNT=0
FAIL_COUNT=0

for result in "${TEST_RESULTS[@]}"; do
    echo "${result}"
    if echo "${result}" | grep -q "PASS"; then
        PASS_COUNT=$((PASS_COUNT + 1))
    else
        FAIL_COUNT=$((FAIL_COUNT + 1))
    fi
done

echo ""
echo "Total: ${#TEST_RESULTS[@]} tests"
echo -e "${GREEN}Passed: ${PASS_COUNT}${NC}"
echo -e "${RED}Failed: ${FAIL_COUNT}${NC}"
echo ""

if [ ${FAIL_COUNT} -eq 0 ]; then
    echo -e "${GREEN}✓ All task management tests passed!${NC}"
    echo ""
    echo "Phase III Task Management Features Verified:"
    echo "  ✓ Task creation"
    echo "  ✓ Task retrieval (all and specific)"
    echo "  ✓ Task updates"
    echo "  ✓ Task filtering"
    echo "  ✓ Task completion"
    echo "  ✓ Task deletion"
    echo "  ✓ Data validation"
    echo "  ✓ Data persistence"
    exit 0
else
    echo -e "${YELLOW}⚠ Some task management tests failed.${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check backend logs: kubectl logs -n ${NAMESPACE} -l app=backend"
    echo "  2. Verify database: kubectl exec -n ${NAMESPACE} -it <backend-pod> -- ls -la test.db"
    echo "  3. Check API endpoints: curl ${BASE_URL}/docs"
    exit 1
fi
