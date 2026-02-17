#!/bin/bash

# Phase III Authentication Feature Verification
# Tests user registration, login, and authentication flows in Kubernetes

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Phase III: Authentication Verification${NC}"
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
TEST_EMAIL="test-$(date +%s)@example.com"
TEST_PASSWORD="TestPass123!"
TEST_NAME="Test User"

echo "Test Configuration:"
echo "  Base URL: ${BASE_URL}"
echo "  Test Email: ${TEST_EMAIL}"
echo ""

# Test 1: Health check
echo -e "${BLUE}Test 1: Application Health${NC}"
HEALTH_RESPONSE=$(curl -s "${BASE_URL}/api/health" 2>/dev/null || echo "")

if echo "${HEALTH_RESPONSE}" | grep -q "ok"; then
    record_test 0 "Application is healthy"
else
    record_test 1 "Application health check failed"
    echo "Cannot proceed with authentication tests"
    exit 1
fi
echo ""

# Test 2: User registration
echo -e "${BLUE}Test 2: User Registration${NC}"
REGISTER_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/register" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\",\"name\":\"${TEST_NAME}\"}" \
    2>/dev/null || echo "")

if echo "${REGISTER_RESPONSE}" | grep -q "id\|user\|success"; then
    record_test 0 "User registration successful"
    echo "Response: ${REGISTER_RESPONSE}"
else
    record_test 1 "User registration failed"
    echo "Response: ${REGISTER_RESPONSE}"
fi
echo ""

# Test 3: User login
echo -e "${BLUE}Test 3: User Login${NC}"
LOGIN_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\"}" \
    -c /tmp/cookies.txt \
    2>/dev/null || echo "")

if echo "${LOGIN_RESPONSE}" | grep -q "token\|session\|success"; then
    record_test 0 "User login successful"
    echo "Response: ${LOGIN_RESPONSE}"

    # Extract token if present
    TOKEN=$(echo "${LOGIN_RESPONSE}" | grep -o '"token":"[^"]*"' | cut -d'"' -f4)
    if [ ! -z "${TOKEN}" ]; then
        echo "Token extracted: ${TOKEN:0:20}..."
    fi
else
    record_test 1 "User login failed"
    echo "Response: ${LOGIN_RESPONSE}"
fi
echo ""

# Test 4: Get current user (authenticated request)
echo -e "${BLUE}Test 4: Get Current User (Authenticated)${NC}"

if [ ! -z "${TOKEN}" ]; then
    USER_RESPONSE=$(curl -s "${BASE_URL}/api/auth/me" \
        -H "Authorization: Bearer ${TOKEN}" \
        2>/dev/null || echo "")
else
    USER_RESPONSE=$(curl -s "${BASE_URL}/api/auth/me" \
        -b /tmp/cookies.txt \
        2>/dev/null || echo "")
fi

if echo "${USER_RESPONSE}" | grep -q "${TEST_EMAIL}"; then
    record_test 0 "Authenticated user retrieval successful"
    echo "Response: ${USER_RESPONSE}"
else
    record_test 1 "Authenticated user retrieval failed"
    echo "Response: ${USER_RESPONSE}"
fi
echo ""

# Test 5: Invalid login attempt
echo -e "${BLUE}Test 5: Invalid Login Attempt${NC}"
INVALID_LOGIN=$(curl -s -w "\n%{http_code}" -X POST "${BASE_URL}/api/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"WrongPassword123!\"}" \
    2>/dev/null || echo "000")

HTTP_CODE=$(echo "${INVALID_LOGIN}" | tail -n1)

if [ "${HTTP_CODE}" = "401" ] || [ "${HTTP_CODE}" = "400" ]; then
    record_test 0 "Invalid login properly rejected"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Invalid login not properly rejected (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 6: Unauthenticated access protection
echo -e "${BLUE}Test 6: Protected Route Access (Unauthenticated)${NC}"
PROTECTED_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/tasks" \
    2>/dev/null || echo "000")

HTTP_CODE=$(echo "${PROTECTED_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "401" ] || [ "${HTTP_CODE}" = "403" ]; then
    record_test 0 "Protected routes require authentication"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Protected routes not properly secured (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 7: User logout
echo -e "${BLUE}Test 7: User Logout${NC}"

if [ ! -z "${TOKEN}" ]; then
    LOGOUT_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/logout" \
        -H "Authorization: Bearer ${TOKEN}" \
        2>/dev/null || echo "")
else
    LOGOUT_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/logout" \
        -b /tmp/cookies.txt \
        2>/dev/null || echo "")
fi

if echo "${LOGOUT_RESPONSE}" | grep -q "success\|logout"; then
    record_test 0 "User logout successful"
    echo "Response: ${LOGOUT_RESPONSE}"
else
    record_test 1 "User logout failed"
    echo "Response: ${LOGOUT_RESPONSE}"
fi
echo ""

# Test 8: Session persistence
echo -e "${BLUE}Test 8: Session Persistence${NC}"
# Login again
LOGIN2_RESPONSE=$(curl -s -X POST "${BASE_URL}/api/auth/login" \
    -H "Content-Type: application/json" \
    -d "{\"email\":\"${TEST_EMAIL}\",\"password\":\"${TEST_PASSWORD}\"}" \
    -c /tmp/cookies2.txt \
    2>/dev/null || echo "")

sleep 2

# Try to access protected resource
PROTECTED2_RESPONSE=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/tasks" \
    -b /tmp/cookies2.txt \
    2>/dev/null || echo "000")

HTTP_CODE=$(echo "${PROTECTED2_RESPONSE}" | tail -n1)

if [ "${HTTP_CODE}" = "200" ]; then
    record_test 0 "Session persists across requests"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Session not persisting (HTTP ${HTTP_CODE})"
fi
echo ""

# Cleanup
rm -f /tmp/cookies.txt /tmp/cookies2.txt 2>/dev/null || true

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
    echo -e "${GREEN}✓ All authentication tests passed!${NC}"
    echo ""
    echo "Phase III Authentication Features Verified:"
    echo "  ✓ User registration"
    echo "  ✓ User login"
    echo "  ✓ Authenticated requests"
    echo "  ✓ Protected routes"
    echo "  ✓ Session management"
    echo "  ✓ User logout"
    exit 0
else
    echo -e "${YELLOW}⚠ Some authentication tests failed.${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check backend logs: kubectl logs -n ${NAMESPACE} -l app=backend"
    echo "  2. Verify database: kubectl exec -n ${NAMESPACE} -it <backend-pod> -- ls -la"
    echo "  3. Check environment variables: kubectl get secret todo-app-secrets -n ${NAMESPACE} -o yaml"
    exit 1
fi
