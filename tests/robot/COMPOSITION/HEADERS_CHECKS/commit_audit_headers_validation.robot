*** Settings ***
Documentation   Commit audit headers that must be rejected with 400 on a composition create, update or delete:
...             a lifecycle state other than complete (532), unknown codes, malformed values,
...             and a change type that contradicts the operation.
...             Every row also checks that no new version was written.
...
...             The code and value rows use update, the one operation that accepts an override (amendment, 250),
...             so the rejection there can only come from the header value itself.
...             Only the status is asserted, not the error text, so the rows don't break when a message changes.
Metadata        TOP_TEST_SUITE    COMPOSITION

Resource        ../../_resources/keywords/composition_keywords.robot
Resource        ../../_resources/keywords/admin_keywords.robot

Suite Setup     Precondition
Suite Teardown  (admin) delete all OPTs
Test Setup      create EHR
Test Teardown   (admin) delete ehr

Force Tags      audit-headers


*** Variables ***
${COMPOSITION_FILE}     minimal_evaluation.en.v1__.json


*** Test Cases ***
Lifecycle State Other Than Complete Is Rejected
    [Documentation]     553 is incomplete and 523 is deleted. Only complete (532) is supported.
    [Template]    the request should be rejected without a new version
    # operation    header                   value
    update         openehr-version          lifecycle_state.code_string="553"
    update         openehr-version          lifecycle_state.code_string="523"

Unknown Codes Are Rejected
    [Documentation]     Codes that are not in the openEHR terminology groups "version lifecycle state"
    ...                 and "audit change type", numeric or not.
    [Template]    the request should be rejected without a new version
    # operation    header                   value
    update         openehr-version          lifecycle_state.code_string="999"
    update         openehr-version          lifecycle_state.code_string="abc"
    update         openehr-audit-details    change_type.code_string="999"
    update         openehr-audit-details    change_type.code_string="abc"

Malformed Header Values Are Rejected
    [Template]    the request should be rejected without a new version
    # operation    header                   value
    update         openehr-audit-details    description.value=no quotes

Change Type That Contradicts The Operation Is Rejected
    [Documentation]     Amendment (250) on update is the only accepted override of the default change type.
    [Template]    the request should be rejected without a new version
    # operation    header                   value
    create         openehr-audit-details    change_type.code_string="250"
    create         openehr-audit-details    change_type.code_string="251"
    update         openehr-audit-details    change_type.code_string="249"
    update         openehr-audit-details    change_type.code_string="523"
    delete         openehr-audit-details    change_type.code_string="250"


*** Keywords ***
Precondition
    Set Library Search Order For Tests
    Upload OPT    minimal/minimal_evaluation.opt

the request should be rejected without a new version
    [Documentation]     Sends one request with the given header and expects 400.
    ...                 create: the EHR has no more compositions than before.
    ...                 update, delete: a fresh composition is still at version 1 and not deleted.
    ...                 The status check doesn't stop the row, so a wrongly accepted request
    ...                 also shows whether it wrote a version.
    [Arguments]         ${operation}    ${header}    ${header_value}
    IF    $operation == 'create'
        ${before}=      count the compositions of the EHR
        create a composition with    ${header}    ${header_value}
        Run Keyword And Continue On Failure    the response status should be 400
        ${after}=       count the compositions of the EHR
        Should Be Equal As Integers    ${after}    ${before}
        ...             msg=A composition was created although the request was rejected.
    ELSE IF    $operation in ('update', 'delete')
        commit a fresh composition
        IF    $operation == 'update'
            update the composition with    ${header}    ${header_value}
        ELSE
            delete the composition with    ${header}    ${header_value}
        END
        Run Keyword And Continue On Failure    the response status should be 400
        the composition should still be at version 1
    ELSE
        Fail    Unknown operation [${operation}]: use create, update or delete.
    END

commit a fresh composition
    [Documentation]     Commits version 1 without audit headers; keeps `${composition_uid}` and `${versioned_object_uid}`.
    commit composition    format=CANONICAL_JSON    composition=${COMPOSITION_FILE}
    Should Be Equal As Strings    ${response.status_code}    201
    Set Test Variable    ${composition_uid}    ${response.json()}[uid][value]
    @{uid}=     Split String    ${composition_uid}    ::
    Set Test Variable    ${versioned_object_uid}    ${uid}[0]
    Set Test Variable    ${composition}    ${response.text}

create a composition with
    [Arguments]         ${header}    ${header_value}
    ${body}=        Get File    ${COMPO DATA SETS}/CANONICAL_JSON/${COMPOSITION_FILE}
    ${headers}=     request headers with    ${header}    ${header_value}
    ${resp}=        POST On Session    ${SUT}    /ehr/${ehr_id}/composition
    ...             data=${body}    headers=${headers}    expected_status=anything
    Set Test Variable    ${response}    ${resp}

update the composition with
    [Arguments]         ${header}    ${header_value}
    ${headers}=     request headers with    ${header}    ${header_value}
    Set To Dictionary    ${headers}    If-Match=${composition_uid}
    ${resp}=        PUT On Session    ${SUT}    /ehr/${ehr_id}/composition/${versioned_object_uid}
    ...             data=${composition}    headers=${headers}    expected_status=anything
    Set Test Variable    ${response}    ${resp}

delete the composition with
    [Arguments]         ${header}    ${header_value}
    ${headers}=     request headers with    ${header}    ${header_value}
    ${resp}=        DELETE On Session    ${SUT}    /ehr/${ehr_id}/composition/${composition_uid}
    ...             headers=${headers}    expected_status=anything
    Set Test Variable    ${response}    ${resp}

request headers with
    [Documentation]     JSON request headers, the authorization of the run and, if given, the one header under test.
    ...                 The header is set with key and value apart, because its values contain `=` themselves.
    [Arguments]         ${header}=${None}    ${header_value}=${None}
    &{headers}=     Create Dictionary    Content-Type=application/json    Accept=application/json
    ...             Prefer=return=representation
    IF    $header is not None
        Set To Dictionary    ${headers}    ${header}    ${header_value}
    END
    IF    '${AUTH_TYPE}' == 'BASIC' or '${AUTH_TYPE}' == 'OAUTH'
        Set To Dictionary    ${headers}    &{authorization}
    END
    RETURN    ${headers}

the response status should be 400
    Should Be Equal As Strings    ${response.status_code}    400
    ...             msg=Expected 400 but got ${response.status_code}: ${response.text}

the composition should still be at version 1
    [Documentation]     A deleted composition answers 204, a new version has another uid.
    ${headers}=     request headers with
    ${resp}=        GET On Session    ${SUT}    /ehr/${ehr_id}/composition/${versioned_object_uid}
    ...             headers=${headers}    expected_status=anything
    Should Be Equal As Strings    ${resp.status_code}    200
    ...             msg=The composition was deleted although the request was rejected.
    Should Be Equal    ${resp.json()}[uid][value]    ${composition_uid}
    ...             msg=A new version was written although the request was rejected.

count the compositions of the EHR
    [Documentation]     Counts the compositions of `${ehr_id}` with AQL, on the session the test already uses.
    ${aql}=         Create Dictionary
    ...             q=SELECT c/uid/value FROM EHR e CONTAINS COMPOSITION c WHERE e/ehr_id/value = '${ehr_id}'
    ${headers}=     request headers with
    ${aql_imp}=     Get Variable Value    ${EHRBASE_AQL_IMP}    ${None}
    IF    $aql_imp is not None
        Set To Dictionary    ${headers}    EHRbase-AQL-IMP=${aql_imp}
    END
    ${resp}=        POST On Session    ${SUT}    /query/aql    json=${aql}    headers=${headers}
    ...             expected_status=200
    ${rows}=        Evaluate    $resp.json().get('rows') or []
    ${count}=       Get Length    ${rows}
    RETURN          ${count}
