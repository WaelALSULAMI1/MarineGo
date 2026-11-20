from typing import Annotated

from fastapi import APIRouter, Depends

from app import users
from app.auth import ROLE_ERROR_RESPONSES, Connection, require_role
from app.users import OwnerSummary, UserAccount

router = APIRouter(prefix="/owner", tags=["boat owner"], responses=ROLE_ERROR_RESPONSES)

BoatOwner = Annotated[UserAccount, Depends(require_role("boat_owner"))]


@router.get("/summary")
def read_owner_summary(owner: BoatOwner, connection: Connection) -> OwnerSummary:
    return users.owner_summary(connection, owner)
