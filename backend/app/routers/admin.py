from typing import Annotated

from fastapi import APIRouter, Depends

from app import users
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.users import AdminSummary, UserAccount

router = APIRouter(prefix="/admin", tags=["administrator"], responses=ROLE_ERROR_RESPONSES)

Administrator = Annotated[UserAccount, Depends(require_role("administrator"))]


@router.get("/summary")
def read_admin_summary(admin: Administrator, connection: Connection) -> AdminSummary:
    return users.admin_summary(connection)
