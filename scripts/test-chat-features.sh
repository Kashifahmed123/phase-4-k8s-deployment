#!/bin/bash

# Phase III AI Chatbot Feature Verification
# Tests AI-powered task management chatbot in Kubernetes deployment

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}========================================${NC}"
echo -e "${BLUE}Phase III: AI Chatbot Verification${NC}"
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
TEST_EMAIL="chattest-$(date +%s)@example.com"
TEST_PASSWORD="TestPass123!"
TEST_NAME="Chat Test User"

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
    -c /tmp/chat_cookies.txt \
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

# Test 1: Chat endpoint availability
echo -e "${BLUE}Test 1: Chat Endpoint Availability${NC}"
CHAT_HEALTH=$(curl -s -w "\n%{http_code}" "${BASE_URL}/api/chat/health" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    2>/dev/null || echo "000")

HTTP_CODE=$(echo "${CHAT_HEALTH}" | tail -n1)

if [ "${HTTP_CODE}" = "200" ]; then
    record_test 0 "Chat endpoint is available"
    echo "HTTP Status: ${HTTP_CODE}"
else
    record_test 1 "Chat endpoint not available (HTTP ${HTTP_CODE})"
fi
echo ""

# Test 2: Simple chat message
echo -e "${BLUE}Test 2: Simple Chat Message${NC}"
SIMPLE_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Hello, can you help me?"}' \
    2>/dev/null || echo "")

if echo "${SIMPLE_CHAT}" | grep -q "response\|message\|reply"; then
    record_test 0 "Simple chat message successful"
    echo "Response preview: $(echo ${SIMPLE_CHAT} | head -c 100)..."
else
    record_test 1 "Simple chat message failed"
    echo "Response: ${SIMPLE_CHAT}"
fi
echo ""

# Test 3: Task creation via chat
echo -e "${BLUE}Test 3: Task Creation via Chat${NC}"
CREATE_TASK_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Create a task: Buy groceries with high priority"}' \
    2>/dev/null || echo "")

if echo "${CREATE_TASK_CHAT}" | grep -qi "task\|created\|added"; then
    record_test 0 "Task creation via chat successful"
    echo "Response preview: $(echo ${CREATE_TASK_CHAT} | head -c 100)..."
else
    record_test 1 "Task creation via chat failed"
    echo "Response: ${CREATE_TASK_CHAT}"
fi
echo ""

# Test 4: List tasks via chat
echo -e "${BLUE}Test 4: List Tasks via Chat${NC}"
LIST_TASKS_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Show me all my tasks"}' \
    2>/dev/null || echo "")

if echo "${LIST_TASKS_CHAT}" | grep -qi "task\|list\|here"; then
    record_test 0 "List tasks via chat successful"
    echo "Response preview: $(echo ${LIST_TASKS_CHAT} | head -c 100)..."
else
    record_test 1 "List tasks via chat failed"
    echo "Response: ${LIST_TASKS_CHAT}"
fi
echo ""

# Test 5: Update task via chat
echo -e "${BLUE}Test 5: Update Task via Chat${NC}"
UPDATE_TASK_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Mark the groceries task as completed"}' \
    2>/dev/null || echo "")

if echo "${UPDATE_TASK_CHAT}" | grep -qi "completed\|updated\|marked"; then
    record_test 0 "Update task via chat successful"
    echo "Response preview: $(echo ${UPDATE_TASK_CHAT} | head -c 100)..."
else
    record_test 1 "Update task via chat failed"
    echo "Response: ${UPDATE_TASK_CHAT}"
fi
echo ""

# Test 6: Natural language understanding
echo -e "${BLUE}Test 6: Natural Language Understanding${NC}"
NLU_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"What do I need to do today?"}' \
    2>/dev/null || echo "")

if echo "${NLU_CHAT}" | grep -qi "task\|todo\|today"; then
    record_test 0 "Natural language understanding working"
    echo "Response preview: $(echo ${NLU_CHAT} | head -c 100)..."
else
    record_test 1 "Natural language understanding failed"
    echo "Response: ${NLU_CHAT}"
fi
echo ""

# Test 7: Context awareness
echo -e "${BLUE}Test 7: Context Awareness${NC}"
# First message
CONTEXT1=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Create a task: Call dentist"}' \
    2>/dev/null || echo "")

sleep 1

# Follow-up message
CONTEXT2=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Make it high priority"}' \
    2>/dev/null || echo "")

if echo "${CONTEXT2}" | grep -qi "priority\|updated\|changed"; then
    record_test 0 "Context awareness working"
    echo "Response preview: $(echo ${CONTEXT2} | head -c 100)..."
else
    record_test 1 "Context awareness not working"
    echo "Response: ${CONTEXT2}"
fi
echo ""

# Test 8: Error handling
echo -e "${BLUE}Test 8: Error Handling${NC}"
ERROR_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Delete task with ID that-does-not-exist"}' \
    2>/dev/null || echo "")

if echo "${ERROR_CHAT}" | grep -qi "not found\|doesn't exist\|cannot\|error"; then
    record_test 0 "Error handling working correctly"
    echo "Response preview: $(echo ${ERROR_CHAT} | head -c 100)..."
else
    record_test 1 "Error handling not working"
    echo "Response: ${ERROR_CHAT}"
fi
echo ""

# Test 9: MCP integration
echo -e "${BLUE}Test 9: MCP Server Integration${NC}"
MCP_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Use the task management tools to show my pending tasks"}' \
    2>/dev/null || echo "")

if echo "${MCP_CHAT}" | grep -qi "task\|pending\|tool"; then
    record_test 0 "MCP server integration working"
    echo "Response preview: $(echo ${MCP_CHAT} | head -c 100)..."
else
    record_test 1 "MCP server integration failed"
    echo "Response: ${MCP_CHAT}"
fi
echo ""

# Test 10: Response time
echo -e "${BLUE}Test 10: Chat Response Time${NC}"
START_TIME=$(date +%s)
TIMING_CHAT=$(curl -s -X POST "${BASE_URL}/api/chat" \
    -H "Content-Type: application/json" \
    ${AUTH_HEADER} \
    -b /tmp/chat_cookies.txt \
    -d '{"message":"Hello"}' \
    2>/dev/null || echo "")
END_TIME=$(date +%s)

RESPONSE_TIME=$((END_TIME - START_TIME))

echo "Response time: ${RESPONSE_TIME}s"

if [ ${RESPONSE_TIME} -le 10 ]; then
    record_test 0 "Chat response time acceptable (${RESPONSE_TIME}s)"
else
    record_test 1 "Chat response time too slow (${RESPONSE_TIME}s)"
fi
echo ""

# Cleanup
rm -f /tmp/chat_cookies.txt 2>/dev/null || true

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
    echo -e "${GREEN}✓ All AI chatbot tests passed!${NC}"
    echo ""
    echo "Phase III AI Chatbot Features Verified:"
    echo "  ✓ Chat endpoint availability"
    echo "  ✓ Natural language processing"
    echo "  ✓ Task creation via chat"
    echo "  ✓ Task listing via chat"
    echo "  ✓ Task updates via chat"
    echo "  ✓ Context awareness"
    echo "  ✓ Error handling"
    echo "  ✓ MCP server integration"
    echo "  ✓ Response time performance"
    exit 0
else
    echo -e "${YELLOW}⚠ Some AI chatbot tests failed.${NC}"
    echo ""
    echo "Troubleshooting:"
    echo "  1. Check backend logs: kubectl logs -n ${NAMESPACE} -l app=backend"
    echo "  2. Verify OpenAI API key: kubectl get secret todo-app-secrets -n ${NAMESPACE} -o yaml"
    echo "  3. Check MCP server status: kubectl exec -n ${NAMESPACE} -it <backend-pod> -- ps aux | grep mcp"
    echo "  4. Test chat endpoint directly: curl ${BASE_URL}/api/chat/health"
    exit 1
fi
