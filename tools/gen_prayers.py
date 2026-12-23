#!/usr/bin/env python3
"""Generates assets/data/prayers.json for Lịch Việt Nam Premium.

The 100 articles are original editorial compilations of traditional Vietnamese
folk prayer formulas (văn khấn cổ truyền). They are not copied from any
copyrighted book. Each article carries its provenance metadata (source,
license, version) as required by the product specification.

Run: python3 tools/gen_prayers.py
"""
import json
import os

SOURCE = ("Biên soạn tổng hợp theo mẫu văn khấn cổ truyền Việt Nam lưu truyền "
          "trong dân gian; không sao chép từ sách có bản quyền.")
LICENSE = "CC BY 4.0 (nội dung biên soạn cho dự án Lịch Việt Nam Premium)"
VERSION = "1.0"

OPENING = "Nam mô A Di Đà Phật! (3 lần)"
CLOSING_DEFAULT = (
    "Chúng con lễ bạc tâm thành, cúi xin chư vị Tôn thần chứng giám, phù hộ độ trì "
    "cho gia đình chúng con thân tâm an lạc, mọi việc hanh thông, vạn sự tốt lành. "
    "Con xin cẩn cáo."
)

# Each entry: (category, title, region, occasion, invocation, petition, offering, tags, closing)
ENTRIES = []


def add(category, title, occasion, invocation, petition, offering, tags=None,
        region="Toàn quốc", closing=None):
    ENTRIES.append({
        "category": category,
        "title": title,
        "region": region,
        "occasion": occasion,
        "invocation": invocation,
        "petition": petition,
        "offering": offering,
        "tags": list(tags or []),
        "closing": closing or CLOSING_DEFAULT,
    })


GIA_TIEN = "Gia tiên"

add(GIA_TIEN, "Văn khấn gia tiên ngày thường (thắp hương mỗi ngày)", "Thắp hương hằng ngày",
    "Con kính lạy Hoàng thiên, Hậu thổ, chư vị Tôn thần.\n"
    "Con kính lạy ngài Bản cảnh Thành hoàng, ngài Bản xứ Thổ địa, ngài Bản gia Táo quân.\n"
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thắp nén hương thơm trên bàn thờ gia tiên, "
     "thành tâm tưởng nhớ công ơn sinh thành dưỡng dục của các bậc Tổ tiên.",
     "Cúi xin các bậc gia tiên chứng giám lòng thành, phù hộ cho con cháu trong nhà mạnh khỏe, "
     "học hành tiến bộ, làm ăn thuận lợi, trên thuận dưới hòa."],
    "hương thơm, nước sạch (hoặc trầu cau, hoa quả tùy tâm)", ["gia tiên", "hằng ngày", "thắp hương"])

add(GIA_TIEN, "Văn khấn lễ gia tiên ngày mồng một đầu tháng", "Mồng 1 âm lịch",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ], cùng các bậc ông bà, cha mẹ đã khuất.",
    ["Hôm nay là ngày mồng một tháng [tháng] năm [năm] âm lịch, đầu tháng đầu tuần, "
     "con sắm sửa lễ vật dâng cúng gia tiên, kính mời các bậc Tổ tiên về chứng giám.",
     "Cúi xin các bậc tiền nhân phù hộ cho tháng mới bình an, công việc trôi chảy, "
     "tài lộc dồi dào, gia đình êm ấm, con cháu biết yêu thương nhau."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn", ["gia tiên", "mồng 1", "đầu tháng"])

add(GIA_TIEN, "Văn khấn gia tiên ngày rằm (15 âm lịch)", "Rằm tháng [tháng]",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay là ngày rằm tháng [tháng] năm [năm] âm lịch, con thành tâm dâng lễ cúng gia tiên, "
     "kính mời các bậc ông bà, cha mẹ về thụ hưởng lễ vật.",
     "Cúi xin gia tiên chứng giám tấm lòng hiếu kính, độ trì cho con cháu mạnh khỏe, "
     "an khang, thịnh vượng, tránh mọi điều không may."],
    "mâm lễ chay hoặc mặn, hoa quả, hương đèn", ["gia tiên", "rằm", "15"])

add(GIA_TIEN, "Văn khấn gia tiên ngày Tết Nguyên Đán", "Mùng 1 Tết",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ], chư vị Tổ tiên đã khuất.",
    ["Nay là ngày mùng một tháng Giêng năm [năm], năm mới đã đến, con kính mời các bậc gia tiên "
     "về sum họp cùng con cháu trong những ngày Tết.",
     "Cúi xin các bậc Tổ tiên phù hộ cho con cháu một năm mới mạnh khỏe, an khang, "
     "học hành đỗ đạt, làm ăn phát đạt, trong ấm ngoài êm."],
    "mâm cỗ ngày Tết, hoa quả, bánh chưng, hương đèn", ["gia tiên", "Tết", "Nguyên Đán"])

add(GIA_TIEN, "Văn khấn cúng gia tiên ngày 30 Tết (tất niên)", "Chiều 30 Tết",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay là ngày [ngày] tháng Chạp năm [năm], ngày cuối năm, con sắm sửa mâm cỗ tất niên "
     "dâng cúng gia tiên, kính mời các bậc ông bà, cha mẹ về ăn Tết cùng con cháu.",
     "Cúi xin gia tiên chứng giám lòng hiếu kính, phù hộ cho năm cũ được trọn vẹn, "
     "năm mới bình an, mọi sự như ý."],
    "mâm cỗ tất niên, hoa quả, trầu cau, hương đèn", ["gia tiên", "tất niên", "30 Tết"], closing=CLOSING_DEFAULT)

add(GIA_TIEN, "Văn khấn gia tiên sáng mùng 1 Tết", "Sáng mùng 1 Tết",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Sáng nay ngày mùng một Tết năm [năm], con thắp hương thơm, dâng hoa quả, bánh mứt lên bàn thờ, "
     "kính chúc các bậc gia tiên một năm mới an lành.",
     "Cúi xin gia tiên ban phước lành cho con cháu cả năm sức khỏe dồi dào, làm ăn thịnh vượng, "
     "con cháu một nhà đoàn kết, hiếu thuận."],
    "hoa quả, bánh mứt, hương đèn, nước trà", ["gia tiên", "mùng 1 Tết", "sáng"])

add(GIA_TIEN, "Văn khấn gia tiên mùng 3 Tết (tiễn đưa sau Tết)", "Mùng 3 Tết",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay đã hết ba ngày Tết, con làm lễ tiễn đưa các bậc gia tiên trở về cõi âm, "
     "gửi theo ít lễ vật và lời chúc.",
     "Cúi xin các bậc Tổ tiên lượng thứ, phù hộ độ trì cho con cháu suốt năm bình an, "
     "công việc hanh thông, gia đạo yên vui."],
    "mâm cơm tiễn, hoa quả, tiền vàng, hương đèn", ["gia tiên", "mùng 3 Tết", "tiễn"])

add(GIA_TIEN, "Văn khấn dọn dẹp, sửa sang bàn thờ gia tiên", "Trước khi lau dọn bàn thờ",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay con xin phép được lau dọn, sắp xếp lại bàn thờ, thay hoa, thay nước, "
     "mong các bậc gia tiên hoan hỷ.",
     "Cúi xin gia tiên chứng giám lòng thành kính, phù hộ cho nhà cửa sạch sẽ, "
     "không khí ấm cúng, con cháu khỏe mạnh, an vui."],
    "hoa tươi, nước sạch, hương thơm", ["gia tiên", "bàn thờ", "dọn dẹp"])

add(GIA_TIEN, "Văn khấn gia tiên cầu an cho người ốm", "Cầu an cho người thân",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ], chư vị Thần Y.",
    ["Hôm nay con thành tâm thắp hương cầu cho ông (bà, cha, mẹ, anh, chị, em) là [Họ tên người bệnh] "
     "chóng khỏi bệnh, ăn ngủ được, thân thể mau bình phục.",
     "Cúi xin gia tiên và chư vị Tôn thần che chở, độ trì cho người bệnh tai qua nạn khỏi, "
     "gia đình vững lòng chăm sóc nhau."],
    "lễ chay, hoa quả, hương đèn", ["gia tiên", "cầu an", "bệnh"])

add(GIA_TIEN, "Văn khấn xin gia tiên phù hộ cho con đi xa", "Tiễn con đi học, đi làm xa",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay con xin thắp hương báo cáo gia tiên việc [Họ tên người đi] đi xa học tập, làm việc, "
     "xin các bậc Tổ tiên phù hộ trên đường đi lại.",
     "Cúi xin gia tiên độ trì cho người đi bình an, gặp nhiều may mắn, học hành thành tài, "
     "công việc tiến triển, sớm ngày trở về sum họp."],
    "lễ chay, hoa quả, trầu cau, hương đèn", ["gia tiên", "đi xa", "cầu an"])

GIỖ = "Giỗ kỵ"

add(GIỖ, "Văn khấn ngày giỗ ông (bà) nội", "Ngày giỗ Ông/Bà nội",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy Hương linh Ông (Bà) nội [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của Ông (Bà), "
     "con cháu trong nhà thành tâm sắm sửa mâm cơm cúng, kính mời Ông (Bà) về dùng lễ.",
     "Cúi xin Ông (Bà) chứng giám lòng hiếu kính của con cháu, phù hộ cho gia đình mạnh khỏe, "
     "làm ăn thuận lợi, con cháu noi gương người xưa mà sống thiện lành."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn, tiền vàng", ["giỗ", "ông bà nội"])

add(GIỖ, "Văn khấn ngày giỗ ông (bà) ngoại", "Ngày giỗ Ông/Bà ngoại",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy Hương linh Ông (Bà) ngoại [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của Ông (Bà) ngoại, "
     "con cháu hai họ thành tâm dâng lễ, tưởng nhớ công ơn sinh thành.",
     "Cúi xin Ông (Bà) về chứng giám, phù hộ cho con cháu trong họ mạnh khỏe, "
     "hòa thuận, học hành và làm ăn đều hanh thông."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn", ["giỗ", "ông bà ngoại"])

add(GIỖ, "Văn khấn ngày giỗ cha (mẹ)", "Ngày giỗ Cha/Mẹ",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy Hương linh Cha (Mẹ) [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của Cha (Mẹ), "
     "con cái, cháu chắt sum họp, kính dâng mâm lễ, thắp nén hương thơm tưởng nhớ công ơn trời biển.",
     "Cúi xin Cha (Mẹ) về thụ hưởng lễ vật, chứng giám tấm lòng của con cháu, "
     "phù hộ cho anh chị em chúng con đoàn kết, mạnh khỏe, làm ăn phát đạt."],
    "mâm cơm cúng, hoa quả, trầu cau, rượu trà, hương đèn", ["giỗ", "cha mẹ"])

add(GIỖ, "Văn khấn ngày giỗ con", "Ngày giỗ con",
    "Con kính lạy chư vị gia tiên nội ngoại.\n"
    "Con kính lạy Hương linh con [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của con, "
     "cha mẹ thành tâm sắm lễ, thắp hương tưởng nhớ đứa con yêu quý.",
     "Cúi xin con về thụ hưởng lễ vật, sớm siêu sinh tịnh độ, "
     "cầu cho gia đình được bình an, thương nhớ con mà sống tốt hơn mỗi ngày."],
    "mâm cơm cúng, hoa quả, bánh kẹo, hương đèn", ["giỗ", "con"], closing=CLOSING_DEFAULT)

add(GIỖ, "Văn khấn ngày giỗ anh (chị) ruột", "Ngày giỗ Anh/Chị",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy Hương linh anh (chị) [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của anh (chị), "
     "em và gia đình thành tâm thắp hương, dâng lễ tưởng nhớ tình thân.",
     "Cúi xin anh (chị) chứng giám, phù hộ cho em và các cháu mạnh khỏe, "
     "mọi việc thuận buồm xuôi gió, gia đình thuận hòa."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn", ["giỗ", "anh chị"])

add(GIỖ, "Văn khấn giỗ đầu (ngày giỗ thứ nhất)", "Giỗ đầu",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy Hương linh [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ đầu của [Họ tên người quá cố], "
     "con cháu thành tâm sắm sửa lễ vật, mời hương linh về thụ hưởng.",
     "Cúi xin hương linh chứng giám lòng thương nhớ của gia đình, "
     "phù hộ cho con cháu mạnh khỏe, bình an, tiếp tục vững bước trên đường đời."],
    "mâm cỗ cúng, hoa quả, trầu cau, tiền vàng, hương đèn", ["giỗ đầu", "giỗ kỵ"])

add(GIỖ, "Văn khấn giỗ hết (mãn tang)", "Giỗ hết",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy Hương linh [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ hết của [Họ tên người quá cố], "
     "con cháu làm lễ mãn tang, dâng mâm cơm cúng cuối kỳ tang.",
     "Cúi xin hương linh về chứng giám, phù hộ cho con cháu vượt qua nỗi buồn, "
     "sống hòa thuận, biết gìn giữ nề nếp gia đình."],
    "mâm cỗ cúng, hoa quả, trầu cau, tiền vàng, hương đèn", ["giỗ hết", "mãn tang"])

add(GIỖ, "Văn khấn ngày giỗ tại từ đường dòng họ", "Giỗ họ",
    "Con kính lạy chư vị Tiên tổ dòng họ [Họ tên dòng họ].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của [Họ tên người quá cố], "
     "toàn thể con cháu trong họ tề tựu tại từ đường, thành tâm dâng lễ.",
     "Cúi xin các bậc Tiên tổ chứng giám, phù hộ cho dòng họ ngày càng phát triển, "
     "con cháu đoàn kết, học hành thành đạt, giữ gìn tôn ti trật tự."],
    "mâm cỗ cúng, hoa quả, trầu cau, rượu trà, hương đèn", ["giỗ họ", "từ đường"])

MUNG1 = "Mùng 1 - Ngày rằm"

add(MUNG1, "Văn khấn mùng 1 Tết tháng Giêng (cúng Thần linh, gia tiên)", "Mồng 1 tháng Giêng",
    "Con kính lạy Hoàng thiên, Hậu thổ, chư vị Tôn thần.\n"
    "Con kính lạy ngài Bản cảnh Thành hoàng, ngài Bản xứ Thổ địa, ngài Bản gia Táo quân.\n"
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay là ngày mùng một tháng Giêng năm [năm], ngày đầu tháng đầu năm, con sắm lễ chay, "
     "thắp hương dâng cúng Thần linh và gia tiên.",
     "Cúi xin chư vị Tôn thần và gia tiên phù hộ cho cả năm mới bình an, may mắn, "
     "tài lộc dồi dào, gia đình thuận hòa."],
    "lễ chay, hoa quả, trầu cau, hương đèn", ["mồng 1", "tháng Giêng", "Tết"])

add(MUNG1, "Văn khấn mùng 1 tháng thường (cúng Thần linh)", "Mồng 1 âm lịch",
    "Con kính lạy Hoàng thiên, Hậu thổ, chư vị Tôn thần.\n"
    "Con kính lạy ngài Đông trù Tư mệnh Táo phủ Thần quân.\n"
    "Con kính lạy ngài Bản cảnh Thành hoàng, ngài Bản xứ Thổ địa.",
    ["Hôm nay là ngày mùng một tháng [tháng] năm [năm] âm lịch, con thành tâm sắm sửa lễ vật, "
     "thắp hương trước án, kính trình chư vị Tôn thần.",
     "Cúi xin chư vị phù hộ độ trì cho gia đình chúng con trong tháng mới mạnh khỏe, "
     "làm ăn phát đạt, tránh mọi điều rủi ro."],
    "lễ chay, hoa quả, hương đèn, nước trà", ["mồng 1", "thần linh"])

add(MUNG1, "Văn khấn ngày rằm tháng Giêng (Tết Nguyên Tiêu)", "Rằm tháng Giêng",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày rằm tháng Giêng năm [năm], Tết Nguyên Tiêu, con sắm lễ cúng Phật, cúng Thần linh "
     "và gia tiên, cầu một năm mới an lành.",
     "Cúi xin chư vị chứng giám lòng thành, phù hộ cho gia đình mạnh khỏe, "
     "công việc hanh thông, con cháu ngoan hiền."],
    "lễ chay, xôi chè, hoa quả, hương đèn", ["rằm", "tháng Giêng", "Nguyên Tiêu"])

add(MUNG1, "Văn khấn ngày rằm tháng Tư (Phật Đản)", "Rằm tháng Tư",
    "Con kính lạy Đức Phật Thích Ca Mâu Ni, chư vị Bồ Tát, chư vị Tôn thần.",
    ["Hôm nay là ngày rằm tháng Tư năm [năm], ngày Đức Phật đản sinh, con thành tâm dâng hương hoa, "
     "lễ chay trước Phật đài.",
     "Cúi xin Đức Phật từ bi gia hộ cho gia đình chúng con bình an, "
     "tâm được thanh tịnh, tránh xa điều ác, làm nhiều việc lành."],
    "lễ chay, hoa sen, hương đèn, nước trong", ["rằm", "Phật Đản", "tháng Tư"],
    closing="Nam mô Bổn Sư Thích Ca Mâu Ni Phật! (3 lần)")

add(MUNG1, "Văn khấn ngày rằm tháng Bảy (Vu Lan)", "Rằm tháng Bảy",
    "Con kính lạy Đức Phật, chư vị Bồ Tát, chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày rằm tháng Bảy năm [năm], lễ Vu Lan báo hiếu, con sắm lễ chay dâng cúng Phật, "
     "cúng gia tiên và cầu siêu cho các hương linh.",
     "Cúi xin Đức Phật và gia tiên chứng giám lòng hiếu thảo, "
     "phù hộ cho cha mẹ, ông bà được mạnh khỏe, trường thọ, gia đình an vui."],
    "lễ chay, hoa quả, hương đèn", ["rằm", "tháng Bảy", "Vu Lan"],
    closing="Nam mô Đại Hiếu Mục Kiền Liên Bồ Tát! (3 lần)")

add(MUNG1, "Văn khấn ngày rằm tháng Tám (Tết Trung Thu)", "Rằm tháng Tám",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày rằm tháng Tám năm [năm], Tết Trung Thu, con sắm mâm cỗ, bánh nướng, bánh dẻo, "
     "hoa quả dâng cúng, kính mời gia tiên về chung vui.",
     "Cúi xin chư vị phù hộ cho các cháu nhỏ trong nhà mạnh khỏe, ngoan ngoãn, "
     "học giỏi, cả nhà quây quần ấm áp."],
    "mâm cỗ Trung Thu, bánh nướng, bánh dẻo, hoa quả, hương đèn", ["rằm", "tháng Tám", "Trung Thu"])

add(MUNG1, "Văn khấn ngày rằm tháng Mười (cúng tổ tiên)", "Rằm tháng Mười",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Hôm nay là ngày rằm tháng Mười năm [năm], con sắm mâm cơm cúng, hoa quả dâng lên bàn thờ gia tiên, "
     "kính mời các bậc Tổ tiên về chứng giám.",
     "Cúi xin gia tiên phù hộ cho con cháu mạnh khỏe, làm ăn thuận lợi, "
     "nhà cửa ấm cúng, mọi việc hanh thông."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn", ["rằm", "tháng Mười", "gia tiên"])

add(MUNG1, "Văn khấn ngày rằm tháng Chạp (rằm cuối năm)", "Rằm tháng Chạp",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày rằm tháng Chạp năm [năm], ngày rằm cuối năm, con sắm lễ cúng Thần linh và gia tiên, "
     "tạ ơn một năm đã qua.",
     "Cúi xin chư vị chứng giám, phù hộ cho những ngày còn lại của năm được bình an, "
     "năm mới đến gần nhiều may mắn."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn", ["rằm", "tháng Chạp", "cuối năm"])

TET = "Tết - Giao thừa"

add(TET, "Văn khấn Giao thừa ngoài trời", "Đêm Giao thừa",
    "Con kính lạy chư vị Tôn thần, chư vị Thần linh cai quản trong khu vực này.",
    ["Nay là giờ phút Giao thừa chuyển sang năm mới [năm], con thành tâm sắm sửa lễ vật, "
     "thắp hương ngoài trời, kính mời chư vị Tôn thần về chứng giám.",
     "Cúi xin chư vị Tôn thần phù hộ cho gia đình chúng con trong năm mới mạnh khỏe, "
     "làm ăn thịnh vượng, tránh mọi tai ương, đón nhiều phúc lộc."],
    "mâm lễ mặn hoặc chay, hoa quả, hương đèn, tiền vàng", ["Giao thừa", "ngoài trời", "Tết"])

add(TET, "Văn khấn Giao thừa trong nhà (cúng gia tiên)", "Đêm Giao thừa",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Nay là giờ phút Giao thừa chuyển sang năm mới [năm], con thắp hương mời các bậc gia tiên "
     "về sum họp đón năm mới cùng con cháu.",
     "Cúi xin gia tiên chứng giám lòng thành, phù hộ cho con cháu một năm mới an khang, "
     "học hành tiến bộ, làm ăn phát đạt."],
    "mâm cơm cúng, bánh chưng, hoa quả, hương đèn", ["Giao thừa", "trong nhà", "gia tiên"])

add(TET, "Văn khấn Giao thừa cúng Thổ Công", "Đêm Giao thừa",
    "Con kính lạy ngài Đông trù Tư mệnh Táo phủ Thần quân, ngài Bản gia Thổ địa.",
    ["Nay là giờ phút Giao thừa, con sắm lễ vật dâng cúng ngài Thổ Công, kính mời ngài "
     "về hưởng lễ, cầu mong đất nhà yên ổn, người người mạnh khỏe.",
     "Cúi xin ngài phù hộ cho gia đình chúng con năm mới bình an, "
     "tài lộc vào nhà, điều dữ được hóa giải."],
    "mâm lễ, hoa quả, hương đèn, nước trà", ["Giao thừa", "Thổ Công"])

add(TET, "Văn khấn cúng Ông Công, Ông Táo ngày 23 tháng Chạp", "23 tháng Chạp",
    "Con kính lạy ngài Đông trù Tư mệnh Táo phủ Thần quân.",
    ["Hôm nay là ngày 23 tháng Chạp năm [năm], con sắm sửa lễ vật tiễn ông Táo về chầu trời, "
     "kính mời ngài về nhận lễ và bẩm báo với Ngọc Hoàng.",
     "Cúi xin ông Táo bẩm báo lời hay ý đẹp, phù hộ gia đình chúng con năm mới "
     "bếp ấm cơm no, mọi sự an lành."],
    "mâm cỗ mặn, cá chép thả ao, hoa quả, hương đèn, tiền vàng", ["23 tháng Chạp", "Táo Quân", "ông Táo"])

add(TET, "Văn khấn cúng Tất niên cuối năm", "Ngày tất niên",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày [ngày] tháng Chạp năm [năm], con sắm mâm cỗ tất niên, thắp hương dâng cúng "
     "Thần linh và gia tiên, tạ ơn một năm qua.",
     "Cúi xin chư vị chứng giám, ban cho gia đình chúng con sức khỏe, "
     "sum vầy đón Tết, năm mới mọi điều tốt lành."],
    "mâm cỗ tất niên, hoa quả, rượu trà, hương đèn", ["tất niên", "cuối năm", "Tết"])

add(TET, "Văn khấn xông đất đầu năm (người xông đất)", "Mùng 1 Tết",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nhà [Họ tên gia chủ].",
    ["Hôm nay là ngày mùng một Tết năm [năm], con là [Họ tên người xông đất] đến chúc Tết gia đình, "
     "kính xin chư vị Tôn thần và gia tiên cho phép con bước vào nhà đầu năm.",
     "Cúi xin chư vị phù hộ cho gia đình năm mới an khang, thịnh vượng, "
     "công việc làm ăn phát đạt, người người khỏe mạnh."],
    "lời chúc Tết, phong bao lì xì (tùy tâm)", ["xông đất", "mùng 1 Tết"])

add(TET, "Văn khấn khai hạ (mùng 7 tháng Giêng)", "Mùng 7 tháng Giêng",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày mùng bảy tháng Giêng năm [năm], ngày khai hạ, con làm lễ hạ cây nêu, "
     "kết thúc những ngày Tết, thắp hương tạ ơn chư vị.",
     "Cúi xin chư vị phù hộ cho con cháu bắt đầu năm mới làm ăn thuận lợi, "
     "học hành chăm chỉ, mọi việc hanh thông."],
    "mâm lễ, hoa quả, trầu cau, hương đèn", ["khai hạ", "mùng 7", "Tết"])

add(TET, "Văn khấn mùng 2 Tết (cúng gia tiên và chúc Tết họ hàng)", "Mùng 2 Tết",
    "Con kính lạy chư vị gia tiên nội ngoại hai họ.",
    ["Hôm nay ngày mùng hai Tết năm [năm], con thắp hương trước bàn thờ gia tiên, "
     "kính chúc các bậc Tổ tiên năm mới an lành, và xin phép đi chúc Tết họ hàng.",
     "Cúi xin gia tiên phù hộ cho cả hai họ một năm mới mạnh khỏe, thuận hòa, "
     "con cháu sum vầy, làm ăn khấm khá."],
    "hoa quả, bánh mứt, hương đèn, nước trà", ["mùng 2 Tết", "gia tiên"])

add(TET, "Văn khấn cúng Tết ở cơ quan, cửa hàng", "Ngày làm việc đầu năm",
    "Con kính lạy chư vị Tôn thần, chư vị Thổ địa cai quản nơi làm việc.",
    ["Hôm nay là ngày [ngày] tháng Giêng năm [năm], con thắp hương khai xuân tại cơ quan (cửa hàng) "
     "[Tên cơ quan, cửa hàng], kính mời chư vị Tôn thần về chứng giám.",
     "Cúi xin chư vị phù hộ cho công việc năm mới thuận lợi, khách hàng đông, "
     "làm ăn phát đạt, mọi người vui vẻ, an toàn."],
    "hoa quả, bánh kẹo, hương đèn, nước trà", ["khai xuân", "cửa hàng", "cơ quan"])

add(TET, "Văn khấn ngày rằm tháng Giêng cầu tài lộc", "Rằm tháng Giêng",
    "Con kính lạy chư vị Tôn thần, chư vị Thần Tài.",
    ["Hôm nay là ngày rằm tháng Giêng năm [năm], con thành tâm sắm lễ cúng chư vị Tôn thần, "
     "kính xin các ngài ban tài tiếp lộc.",
     "Cúi xin chư vị phù hộ cho con cháu làm ăn phát đạt, tiền vào như nước, "
     "giữ của bền lâu, làm việc thiện lành."],
    "mâm lễ, hoa quả, hương đèn, tiền vàng", ["rằm", "tháng Giêng", "tài lộc"])

THANTAI = "Thần Tài - Thổ Công - Táo Quân"

add(THANTAI, "Văn khấn Thần Tài buổi sáng mồng 1", "Mồng 1 âm lịch",
    "Con kính lạy ngài Thần Tài vị tiền, chư vị Tôn thần.",
    ["Hôm nay là ngày mùng một tháng [tháng] năm [năm], con xin phép thắp hương trước bàn thờ Thần Tài, "
     "dâng lễ vật lòng thành.",
     "Cúi xin ngài Thần Tài phù hộ cho con cháu buôn bán thuận lợi, "
     "tiền bạc dồi dào, tránh thất thoát, tiêu dùng hợp lý."],
    "hoa quả, xôi chè, hương đèn, nước trà", ["Thần Tài", "mồng 1", "tài lộc"])

add(THANTAI, "Văn khấn Thần Tài ngày rằm", "Rằm âm lịch",
    "Con kính lạy ngài Thần Tài vị tiền, ngài Thổ Công.",
    ["Hôm nay là ngày rằm tháng [tháng] năm [năm], con sắm lễ cúng Thần Tài và Thổ Công, "
     "thắp hương cầu mong tháng mới làm ăn phát đạt.",
     "Cúi xin chư vị phù hộ cho cửa hàng (công việc) của con buôn may bán đắt, "
     "khách quý tìm đến, gia đình ấm no."],
    "mâm lễ mặn hoặc chay, hoa quả, hương đèn", ["Thần Tài", "rằm"])

add(THANTAI, "Văn khấn Thổ Công hằng ngày", "Thắp hương mỗi ngày",
    "Con kính lạy ngài Bản gia Thổ Công, ngài Thổ địa chính thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thắp hương trước bàn thờ Thổ Công, "
     "dâng lòng thành kính.",
     "Cúi xin ngài Thổ Công phù hộ cho đất nhà yên ổn, nhà cửa sạch sẽ, "
     "người trong nhà mạnh khỏe, đi lại bình an."],
    "hương thơm, nước sạch, hoa quả tùy tâm", ["Thổ Công", "hằng ngày"])

add(THANTAI, "Văn khấn cúng Thổ Công khi sửa chữa nhà", "Trước khi sửa nhà",
    "Con kính lạy ngài Bản gia Thổ Công, ngài Bản cảnh Thành hoàng.",
    ["Hôm nay con xin phép được sửa chữa, sơn quét nhà cửa, xin thắp hương báo cáo ngài Thổ Công "
     "và xin phép khởi công.",
     "Cúi xin ngài che chở cho việc sửa chữa được thuận lợi, thợ thầy bình an, "
     "công trình bền đẹp, gia đình không bị xáo trộn."],
    "lễ chay, hoa quả, trầu cau, hương đèn", ["Thổ Công", "sửa nhà"])

add(THANTAI, "Văn khấn Táo Quân (Ông Công) ngày thường", "Thắp hương mỗi ngày",
    "Con kính lạy ngài Đông trù Tư mệnh Táo phủ Thần quân.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thắp hương trước bàn thờ Táo quân, "
     "dâng lòng thành kính.",
     "Cúi xin ngài Táo quân giữ cho bếp lửa an toàn, cơm no áo ấm, "
     "gia đình thuận hòa, không xảy ra hỏa hoạn, đau ốm."],
    "hương thơm, nước sạch, hoa quả tùy tâm", ["Táo Quân", "hằng ngày"])

add(THANTAI, "Văn khấn cúng Ông Công, Ông Táo ngày 23 tháng Chạp (đầy đủ)", "23 tháng Chạp",
    "Con kính lạy ngài Đông trù Tư mệnh Táo phủ Thần quân, ngài Thổ Công, ngài Hành khiển.",
    ["Hôm nay là ngày 23 tháng Chạp năm [năm], con sắm đủ lễ vật: mũ áo, tiền vàng, cá chép, "
     "mâm cơm, hoa quả để tiễn ông Táo về trời.",
     "Cúi xin ông Táo báo cáo việc tốt việc lành của gia đình, xin Ngọc Hoàng ban phước, "
     "phù hộ năm mới an vui, no ấm."],
    "mũ áo, tiền vàng, cá chép, mâm cỗ, hoa quả, hương đèn", ["Táo Quân", "23 tháng Chạp"])

add(THANTAI, "Văn khấn cúng Thần Tài ngày khai trương cửa hàng", "Ngày khai trương",
    "Con kính lạy ngài Thần Tài vị tiền, ngài Thổ Công, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], cửa hàng [Tên cửa hàng] chính thức khai trương, "
     "con thắp hương cúng Thần Tài, Thổ Công, kính mời chư vị về chứng giám.",
     "Cúi xin chư vị phù hộ cho cửa hàng buôn may bán đắt, khách đến đông, "
     "tiền tài hưng thịnh, làm ăn lâu dài."],
    "mâm lễ mặn, hoa quả, hương đèn, tiền vàng", ["Thần Tài", "khai trương"])

add(THANTAI, "Văn khấn Thần Tài ngày vía (mùng 10 tháng Giêng)", "Ngày vía Thần Tài",
    "Con kính lạy ngài Thần Tài vị tiền.",
    ["Hôm nay là ngày mùng mười tháng Giêng năm [năm], ngày vía Thần Tài, con sắm lễ vật "
     "dâng cúng ngài, xin cầu một năm tài lộc.",
     "Cúi xin ngài ban tài tiếp lộc cho con cháu làm ăn phát đạt, "
     "chi tiêu tiết kiệm, của cải bền lâu."],
    "lễ mặn, hoa quả, hương đèn, tiền vàng", ["Thần Tài", "vía", "mùng 10 tháng Giêng"])

add(THANTAI, "Văn khấn cúng Thổ Công khi chuyển đến nhà mới", "Ngày dọn đến nhà mới",
    "Con kính lạy ngài Bản gia Thổ Công, ngài Bản cảnh Thành hoàng, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], gia đình con dọn đến ở nhà mới tại "
     "[Địa chỉ], con sắm lễ báo cáo và xin phép ngài Thổ Công coi sóc.",
     "Cúi xin ngài phù hộ cho ngôi nhà mới ấm cúng, gia đình mạnh khỏe, "
     "hàng xóm thuận hòa, cuộc sống ngày càng tốt đẹp."],
    "mâm lễ, hoa quả, trầu cau, hương đèn", ["Thổ Công", "nhà mới"])

add(THANTAI, "Văn khấn cúng Thần Tài cuối năm (tất niên cửa hàng)", "Cuối năm",
    "Con kính lạy ngài Thần Tài, ngài Thổ Công, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng Chạp năm [năm], con làm lễ tất niên cửa hàng, tạ ơn ngài Thần Tài "
     "và Thổ Công đã phù hộ một năm buôn bán.",
     "Cúi xin chư vị tiếp tục phù hộ cho năm mới buôn may bán đắt, "
     "sức khỏe dồi dào, gia đình hạnh phúc."],
    "mâm cỗ tất niên, hoa quả, hương đèn, tiền vàng", ["Thần Tài", "tất niên"])

VULAN = "Vu Lan - Lễ Phật"

add(VULAN, "Văn khấn lễ Phật tại chùa (Đức Phật Thích Ca)", "Đi lễ chùa",
    "Con kính lạy Đức Phật Thích Ca Mâu Ni, chư vị Bồ Tát, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con đến chùa [Tên chùa] thành tâm dâng hương hoa, "
     "lễ chay trước Phật đài.",
     "Cúi xin Đức Phật từ bi gia hộ cho con và gia đình bình an, "
     "tâm được thanh tịnh, trí tuệ sáng suốt, làm nhiều việc thiện."],
    "hương hoa, hoa quả, lễ chay", ["lễ Phật", "chùa"],
    closing="Nam mô Bổn Sư Thích Ca Mâu Ni Phật! (3 lần)")

add(VULAN, "Văn khấn lễ Vu Lan báo hiếu", "Rằm tháng Bảy",
    "Con kính lạy Đức Phật, chư vị Bồ Tát, chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày rằm tháng Bảy năm [năm], lễ Vu Lan báo hiếu, con thành tâm dâng lễ chay "
     "cúng Phật, cúng gia tiên, cầu siêu cho các hương linh.",
     "Cúi xin Đức Phật gia hộ cho cha mẹ, ông bà hiện tiền mạnh khỏe, trường thọ; "
     "các bậc tiền nhân đã khuất sớm về cõi an lành."],
    "lễ chay, hoa quả, hương đèn", ["Vu Lan", "báo hiếu", "rằm tháng Bảy"],
    closing="Nam mô Đại Hiếu Mục Kiền Liên Bồ Tát! (3 lần)")

add(VULAN, "Văn khấn cầu siêu cho hương linh ông bà cha mẹ", "Lễ cầu siêu",
    "Con kính lạy Đức Phật, chư vị Bồ Tát, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thành tâm dâng lễ cầu siêu cho hương linh "
     "[Họ tên người quá cố].",
     "Cúi xin Đức Phật từ bi tiếp dẫn hương linh sớm siêu sinh tịnh độ, "
     "gia đình chúng con được an lòng, sống thiện lành, làm nhiều việc phước."],
    "lễ chay, hương hoa, hoa quả", ["cầu siêu", "hương linh"],
    closing="Nam mô A Di Đà Phật! (3 lần)")

add(VULAN, "Văn khấn lễ cầu an tại chùa", "Lễ cầu an",
    "Con kính lạy Đức Phật, chư vị Bồ Tát, chư vị Hộ pháp.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con tên là [Họ tên], đến chùa dâng lễ cầu an "
     "cho bản thân và gia đình.",
     "Cúi xin chư Phật, chư Bồ Tát gia hộ cho chúng con tiêu tai giải nạn, "
     "thân tâm an lạc, gia đạo bình an."],
    "lễ chay, hoa quả, hương đèn", ["cầu an", "chùa"],
    closing="Nam mô Quan Thế Âm Bồ Tát! (3 lần)")

add(VULAN, "Văn khấn cúng Rằm tháng Bảy tại nhà (cúng chúng sinh)", "Rằm tháng Bảy",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại, các vong linh chúng sinh.",
    ["Hôm nay là ngày rằm tháng Bảy năm [năm], con sắm lễ chay cúng gia tiên, đồng thời bày lễ ngoài sân "
     "cúng chúng sinh, phát tâm bố thí.",
     "Cúi xin chư vị chứng giám, cho các vong linh được nhận lễ, sớm siêu thoát, "
     "gia đình chúng con được bình an, làm nhiều điều thiện."],
    "cháo trắng, bỏng ngô, hoa quả, nước, hương đèn", ["Vu Lan", "cúng chúng sinh", "rằm tháng Bảy"])

add(VULAN, "Văn khấn cúng Phật đầu năm (lễ chùa đầu xuân)", "Đầu năm",
    "Con kính lạy Đức Phật Thích Ca Mâu Ni, chư vị Bồ Tát.",
    ["Năm mới [năm] đã đến, hôm nay là ngày [ngày] tháng Giêng, con đến chùa [Tên chùa] thắp hương lễ Phật, "
     "cầu một năm an lành.",
     "Cúi xin Đức Phật gia hộ cho con và gia đình năm mới mạnh khỏe, "
     "học hành và làm ăn thuận lợi, tâm an trí sáng."],
    "hương hoa, hoa quả, lễ chay", ["lễ chùa", "đầu năm"],
    closing="Nam mô Bổn Sư Thích Ca Mâu Ni Phật! (3 lần)")

add(VULAN, "Văn khấn thả phóng sinh (phát nguyện)", "Ngày lễ, ngày rằm",
    "Con kính lạy Đức Phật, chư vị Bồ Tát.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thành tâm phát nguyện thả phóng sinh, "
     "cứu các sinh linh nhỏ bé, cầu nguyện cho gia đình và chúng sinh.",
     "Cúi xin Đức Phật chứng giám lòng từ, gia hộ cho con cháu mạnh khỏe, "
     "trường thọ, tránh được tai ương, oán kết tiêu trừ."],
    "lễ chay, hương hoa, nước sạch", ["phóng sinh", "từ bi"],
    closing="Nam mô A Di Đà Phật! (3 lần)")

add(VULAN, "Văn khấn cúng Phật ngày vía Quan Thế Âm", "19/2, 19/6, 19/9 âm lịch",
    "Con kính lạy Đức Quan Thế Âm Bồ Tát, chư vị Bồ Tát, chư vị Hộ pháp.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày vía Đức Quan Thế Âm Bồ Tát, "
     "con thành tâm dâng hương hoa, lễ chay cúng Phật.",
     "Cúi xin Đức Bồ Tát đại từ đại bi lắng nghe tiếng khổ của chúng sinh, "
     "gia hộ cho gia đình chúng con tai qua nạn khỏi, tâm được an bình."],
    "lễ chay, hoa quả, hương đèn", ["Quan Thế Âm", "vía"],
    closing="Nam mô Quan Thế Âm Bồ Tát! (3 lần)")

NHAP_TRACH = "Nhập trạch - Động thổ - Khai trương"

add(NHAP_TRACH, "Văn khấn nhập trạch (cúng vào nhà mới)", "Ngày nhập trạch",
    "Con kính lạy Hoàng thiên, Hậu thổ, chư vị Tôn thần.\n"
    "Con kính lạy ngài Bản cảnh Thành hoàng, ngài Bản gia Thổ Công, ngài Bản gia Táo quân.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], gia đình con dọn đến ở nhà mới tại [Địa chỉ], "
     "con sắm sửa lễ vật, thắp hương báo cáo chư vị Tôn thần.",
     "Cúi xin chư vị Tôn thần chứng giám, phù hộ cho ngôi nhà mới bình an, "
     "gia đình mạnh khỏe, làm ăn phát đạt, khí vượng tài vinh."],
    "mâm lễ mặn, hoa quả, trầu cau, hương đèn, tiền vàng", ["nhập trạch", "nhà mới"])

add(NHAP_TRACH, "Văn khấn động thổ (khởi công xây dựng)", "Ngày động thổ",
    "Con kính lạy chư vị Tôn thần, ngài Bản cảnh Thành hoàng, ngài Bản xứ Thổ địa.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày tốt, gia đình con tại [Địa chỉ] "
     "xin phép động thổ khởi công xây dựng [Công trình].",
     "Cúi xin chư vị Tôn thần cho phép khởi công, phù hộ thợ thầy bình an, "
     "công trình thuận lợi, bền vững, không xảy ra tai nạn."],
    "mâm lễ, hoa quả, trầu cau, rượu, hương đèn, tiền vàng", ["động thổ", "xây dựng"])

add(NHAP_TRACH, "Văn khấn khai trương cửa hàng, công ty", "Ngày khai trương",
    "Con kính lạy Hoàng thiên, Hậu thổ, chư vị Tôn thần.\n"
    "Con kính lạy ngài Bản cảnh Thành hoàng, ngài Thần Tài vị tiền.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], cửa hàng (công ty) [Tên] tại [Địa chỉ] "
     "chính thức khai trương, con sắm lễ báo cáo chư vị Tôn thần.",
     "Cúi xin chư vị phù hộ cho việc buôn bán ngày càng phát đạt, khách hàng tin tưởng, "
     "tiền tài hưng thịnh, làm ăn chân chính, bền lâu."],
    "mâm lễ mặn, hoa quả, hương đèn, tiền vàng", ["khai trương", "cửa hàng", "công ty"])

add(NHAP_TRACH, "Văn khấn cất nóc (thượng lương)", "Ngày cất nóc",
    "Con kính lạy chư vị Tôn thần, ngài Thổ địa.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], gia đình con làm lễ cất nóc ngôi nhà tại [Địa chỉ], "
     "kính báo chư vị Tôn thần.",
     "Cúi xin chư vị phù hộ cho ngôi nhà vững chãi, che mưa che nắng, "
     "gia đình sum vầy, mạnh khỏe, an khang."],
    "mâm lễ, hoa quả, trầu cau, hương đèn", ["cất nóc", "thượng lương"])

add(NHAP_TRACH, "Văn khấn nhập trạch nhà thuê, căn hộ chung cư", "Ngày dọn vào ở",
    "Con kính lạy chư vị Tôn thần, ngài Thổ Công.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], gia đình con dọn đến ở [căn hộ/nhà thuê] tại [Địa chỉ], "
     "con thắp hương báo cáo chư vị.",
     "Cúi xin chư vị phù hộ cho chỗ ở mới yên ổn, sạch sẽ, "
     "gia đình mạnh khỏe, hòa thuận với hàng xóm, công việc thuận lợi."],
    "lễ chay, hoa quả, hương đèn, nước trà", ["nhập trạch", "thuê nhà", "căn hộ"])

add(NHAP_TRACH, "Văn khấn sửa chữa, cải tạo nhà cửa", "Trước khi cải tạo",
    "Con kính lạy ngài Bản gia Thổ Công, chư vị Tôn thần.",
    ["Hôm nay con xin phép ngài Thổ Công cho sửa chữa, cải tạo nhà cửa tại [Địa chỉ], "
     "con xin chọn ngày tốt để khởi công.",
     "Cúi xin ngài phù hộ cho việc sửa chữa được suôn sẻ, thợ thầy an toàn, "
     "công trình đẹp bền, gia đình không bị ảnh hưởng."],
    "lễ chay, hoa quả, hương đèn", ["sửa nhà", "cải tạo"])

add(NHAP_TRACH, "Văn khấn xây mộ (táng cũ, cải táng)", "Ngày cải táng",
    "Con kính lạy chư vị Tôn thần cai quản khu vực, ngài Thổ địa.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con cháu xin phép chư vị Tôn thần được cải táng "
     "cho [Họ tên người quá cố] tại [Địa điểm].",
     "Cúi xin chư vị chứng giám, che chở cho việc làm được thuận lợi, "
     "phần mộ mới yên ổn, con cháu được bình an."],
    "mâm lễ, hoa quả, trầu cau, hương đèn, tiền vàng", ["cải táng", "xây mộ"])

add(NHAP_TRACH, "Văn khấn mở cửa hàng sau ngày khai trương (ngày làm việc đầu tiên)", "Ngày đầu mở cửa",
    "Con kính lạy ngài Thần Tài, ngài Thổ Công.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày đầu tiên cửa hàng [Tên] mở cửa đón khách, "
     "con thắp hương cầu mong thuận lợi.",
     "Cúi xin chư vị phù hộ cho khách tới đông, việc bán buôn chạy, "
     "lời nói phải lòng khách, tài lộc tăng thêm mỗi ngày."],
    "lễ chay, hoa quả, hương đèn, nước trà", ["khai trương", "mở cửa"])

add(NHAP_TRACH, "Văn khấn động thổ làm đường, cầu cống", "Ngày khởi công",
    "Con kính lạy chư vị Tôn thần, ngài Thổ địa, ngài Sơn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], chúng con xin phép chư vị Tôn thần làm việc "
     "sửa đường, làm cầu tại [Địa điểm].",
     "Cúi xin chư vị phù hộ cho công trình đúng tiến độ, an toàn, "
     "người đi lại qua đây được bình an, mưa thuận gió hòa."],
    "mâm lễ, hoa quả, trầu cau, hương đèn, tiền vàng", ["động thổ", "công trình"])

add(NHAP_TRACH, "Văn khấn khai trương cửa hàng ăn uống", "Ngày khai trương",
    "Con kính lạy ngài Thần Tài, ngài Thổ Công, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], quán ăn [Tên quán] khai trương, "
     "con thắp hương cúng chư vị Tôn thần, cầu việc buôn bán thuận lợi.",
     "Cúi xin chư vị phù hộ cho quán luôn đông khách, đồ ăn ngon sạch, "
     "khách quay lại nhiều lần, làm ăn phát đạt, an toàn vệ sinh."],
    "mâm lễ mặn, hoa quả, hương đèn, tiền vàng", ["khai trương", "quán ăn"])

add(NHAP_TRACH, "Văn khấn đặt bàn thờ Thổ Công ở nhà mới", "Ngày đặt bàn thờ",
    "Con kính lạy ngài Thổ Công, ngài Thổ địa chính thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày tốt, gia đình con xin đặt bàn thờ Thổ Công "
     "tại nhà mới [Địa chỉ].",
     "Cúi xin ngài giáng lâm chứng giám, phù hộ cho nhà cửa yên ấm, "
     "đất đai vượng khí, người trong nhà khỏe mạnh, an vui."],
    "hoa quả, trầu cau, hương đèn, nước trà", ["Thổ Công", "bàn thờ", "nhà mới"])

CUOI = "Cưới hỏi - Dâng hương"

add(CUOI, "Văn khấn lễ ăn hỏi (đính hôn)", "Lễ ăn hỏi",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên hai họ.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày lành tháng tốt, nhà trai chúng con mang trầu cau, "
     "lễ vật đến xin được kết duyên cùng con gái nhà [Họ nhà gái].",
     "Cúi xin chư vị Tôn thần và gia tiên hai họ chứng giám, phù hộ cho đôi trẻ "
     "yêu thương nhau, sống thuận hòa, hạnh phúc bền lâu."],
    "trầu cau, lễ vật ăn hỏi, hoa quả, hương đèn", ["ăn hỏi", "đính hôn", "cưới"])

add(CUOI, "Văn khấn lễ vu quy (nhà gái tiễn con về nhà chồng)", "Lễ vu quy",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại họ [Họ nhà gái].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày lành tháng tốt, chúng con tiễn con gái "
     "là [Tên con gái] về nhà chồng [Tên chú rể].",
     "Cúi xin chư vị Tôn thần và gia tiên chứng giám, phù hộ cho vợ chồng trẻ "
     "thương yêu, kính trọng hai bên gia đình, làm ăn sinh sống hạnh phúc."],
    "mâm lễ, trầu cau, hoa quả, hương đèn", ["vu quy", "cưới", "nhà gái"])

add(CUOI, "Văn khấn lễ thành hôn (đón dâu)", "Lễ thành hôn",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên hai họ.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày lành tháng tốt, hôn lễ của "
     "[Tên chú rể] và [Tên cô dâu] được cử hành trước bàn thờ gia tiên.",
     "Cúi xin chư vị Tôn thần và gia tiên chứng giám, se duyên cho đôi vợ chồng mới "
     "trăm năm hạnh phúc, sớm sinh con cái, gia đình ấm no."],
    "mâm lễ, trầu cau, hoa quả, hương đèn", ["thành hôn", "đón dâu", "cưới"])

add(CUOI, "Văn khấn lễ tơ hồng, dâng hương tổ tiên ngày cưới", "Ngày cưới",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại hai họ.",
    ["Hôm nay là ngày cưới của chúng con, chúng con thành tâm dâng hương, "
     "báo cáo với gia tiên về việc nên vợ nên chồng.",
     "Cúi xin gia tiên chứng giám, phù hộ cho vợ chồng mới sống có nghĩa có tình, "
     "cùng nhau xây dựng gia đình ấm êm."],
    "trầu cau, hoa quả, hương đèn, nước trà", ["cưới", "tơ hồng", "gia tiên"])

add(CUOI, "Văn khấn dâng hương ngày giỗ Tổ Hùng Vương", "Mùng 10 tháng Ba",
    "Con kính lạy các Vua Hùng, chư vị Tiên tổ dân tộc.",
    ["Hôm nay là ngày mùng mười tháng Ba năm [năm], ngày giỗ Tổ Hùng Vương, "
     "con thành tâm dâng hương hoa, lễ vật tưởng nhớ công ơn các Vua Hùng đã có công dựng nước.",
     "Cúi xin các ngài phù hộ cho đất nước thái hòa, nhân dân ấm no, "
     "con cháu một lòng đoàn kết, giữ gìn non sông."],
    "hương hoa, hoa quả, lễ chay", ["Giỗ Tổ", "Hùng Vương", "mùng 10 tháng Ba"])

add(CUOI, "Văn khấn dâng hương tại đền, chùa, miếu", "Thăm đền chùa miếu",
    "Con kính lạy chư vị Tôn thần, chư vị Thần linh cai quản nơi này.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con đến [tên đền/chùa/miếu] thành tâm dâng hương hoa, "
     "lễ vật trước án.",
     "Cúi xin chư vị chứng giám lòng thành, phù hộ cho con và gia đình mạnh khỏe, "
     "bình an, việc gì cũng thuận lợi."],
    "hương hoa, hoa quả, lễ chay", ["dâng hương", "đền", "chùa", "miếu"])

add(CUOI, "Văn khấn tạ lễ (tạ ơn sau khi việc thành)", "Sau khi việc đã thành",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], việc [tên việc] của con đã hoàn thành "
     "như ý nguyện, con sắm lễ tạ ơn chư vị.",
     "Cúi xin chư vị nhận lễ tạ lòng thành, tiếp tục phù hộ cho con cháu "
     "trên bước đường sắp tới, mọi việc hanh thông."],
    "mâm lễ, hoa quả, trầu cau, hương đèn", ["tạ lễ", "tạ ơn"])

add(CUOI, "Văn khấn dâng hương tưởng niệm anh hùng liệt sĩ", "Ngày 27/7, ngày lễ lớn",
    "Con kính lạy chư vị anh hùng liệt sĩ, chư vị tiền bối đã hy sinh vì Tổ quốc.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thành tâm thắp nén hương thơm, "
     "tưởng nhớ công ơn các anh hùng liệt sĩ đã ngã xuống vì độc lập, tự do.",
     "Cúi xin các anh linh chứng giám, phù hộ cho đất nước hòa bình, "
     "nhân dân no ấm, thế hệ trẻ noi gương cha anh mà sống có ích."],
    "hương hoa, hoa quả, lễ chay (tùy tâm)", ["tưởng niệm", "liệt sĩ"])

TANGLE = "Tang lễ"

add(TANGLE, "Văn khấn khi nhập quan", "Lễ nhập quan",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con cháu làm lễ nhập quan cho "
     "[Họ tên người quá cố], kính báo chư vị Tôn thần và gia tiên.",
     "Cúi xin chư vị chứng giám, đưa linh hồn [Họ tên người quá cố] về cõi an lành, "
     "phù hộ cho con cháu trong nhà bình an, lo tròn tang sự."],
    "hương đèn, hoa quả, trầu cau")

add(TANGLE, "Văn khấn lễ động quan (đưa tang)", "Lễ động quan",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.\n"
    "Con kính lạy chư vị Thần linh cai quản đường đi.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], giờ [giờ] tốt, con cháu đưa tiễn "
     "[Họ tên người quá cố] về nơi an nghỉ cuối cùng.",
     "Cúi xin chư vị Tôn thần, chư vị Thần linh che chở cho linh hồn [Họ tên người quá cố] "
     "về cõi vĩnh hằng thanh thản, cho đoàn đưa tang được bình an."],
    "hương đèn, hoa quả, tiền vàng")

add(TANGLE, "Văn khấn lễ hạ huyệt (an táng)", "Lễ hạ huyệt",
    "Con kính lạy chư vị Tôn thần cai quản khu vực, ngài Thổ địa, ngài Sơn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con cháu xin phép chư vị Tôn thần "
     "được an táng [Họ tên người quá cố] tại [Địa điểm].",
     "Cúi xin chư vị Tôn thần chứng giám, nhận linh hồn [Họ tên người quá cố], "
     "che chở phần mộ yên ổn, phù hộ con cháu bình an."],
    "hương đèn, hoa quả, trầu cau, tiền vàng")

add(TANGLE, "Văn khấn cúng tuyệt đối (lễ an vị mộ)", "Sau khi an táng",
    "Con kính lạy chư vị Tôn thần, ngài Thổ địa, ngài Sơn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con cháu làm lễ an vị phần mộ "
     "cho [Họ tên người quá cố], "
     "kính báo chư vị Tôn thần.",
     "Cúi xin chư vị phù hộ cho phần mộ được yên ổn, hương linh sớm siêu thoát, "
     "con cháu trong nhà mạnh khỏe, an lành."],
    "hương đèn, hoa quả, trầu cau")

add(TANGLE, "Văn khấn cúng hết tang (mãn tang)", "Lễ mãn tang",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con cháu làm lễ hết tang cho "
     "[Họ tên người quá cố], kính báo gia tiên và chư vị Tôn thần.",
     "Cúi xin chư vị chứng giám, cho con cháu từ nay tiếp tục cuộc sống bình thường, "
     "giữ gìn nề nếp gia đình, thương nhớ người đã khuất."],
    "mâm cỗ cúng, hoa quả, trầu cau, hương đèn, tiền vàng")

add(TANGLE, "Văn khấn cúng 49 ngày (chung thất)", "Ngày 49",
    "Con kính lạy Đức Phật, chư vị Bồ Tát, chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày chung thất (49 ngày) của "
     "[Họ tên người quá cố], con cháu thành tâm sắm lễ cúng, thỉnh chư Tăng tụng kinh cầu siêu.",
     "Cúi xin chư vị chứng giám, tiếp dẫn hương linh [Họ tên người quá cố] sớm về cõi an lành, "
     "con cháu trong nhà được bình an."],
    "mâm cơm cúng, hoa quả, hương đèn, tiền vàng")

add(TANGLE, "Văn khấn cúng 100 ngày (bách nhật)", "Ngày 100",
    "Con kính lạy Đức Phật, chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], ngày trăm ngày (bách nhật) của "
     "[Họ tên người quá cố], con cháu làm lễ cúng, tưởng nhớ công ơn.",
     "Cúi xin chư vị chứng giám, cho hương linh [Họ tên người quá cố] được yên nghỉ, "
     "con cháu trong nhà vượt qua nỗi buồn, mạnh khỏe, đoàn kết."],
    "mâm cơm cúng, hoa quả, hương đèn, tiền vàng")

CAUAN = "Cầu an - Giải hạn - Khấn nguyện"

add(CAUAN, "Văn khấn cúng sao giải hạn đầu năm", "Đầu năm",
    "Con kính lạy chư vị Tôn thần, chư vị Tinh quân.",
    ["Năm [năm] đã đến, con là [Họ tên], sinh năm [năm sinh], tuổi [Can Chi], "
     "thành tâm làm lễ dâng sao giải hạn tại [địa điểm].",
     "Cúi xin chư vị Tinh quân soi xét, hóa giải điều xấu, ban phúc lành, "
     "cho con và gia đình năm mới bình an, mạnh khỏe, làm ăn thuận lợi."],
    "lễ chay, hoa quả, hương đèn, đèn nến", ["giải hạn", "sao", "đầu năm"])

add(CAUAN, "Văn khấn cầu an đầu năm tại nhà", "Đầu năm",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Năm mới [năm] đã đến, con thành tâm thắp hương trước bàn thờ, cầu an cho cả gia đình.",
     "Cúi xin chư vị phù hộ cho ông bà, cha mẹ được trường thọ, "
     "con cháu mạnh khỏe, học hành tiến bộ, gia đình thuận hòa."],
    "lễ chay, hoa quả, hương đèn", ["cầu an", "đầu năm"])

add(CAUAN, "Văn khấn cầu duyên, cầu tình duyên hạnh phúc", "Tùy duyên",
    "Con kính lạy chư vị Tôn thần, ngài Nguyệt Lão Tiên ông.",
    ["Con tên là [Họ tên], nay thành tâm thắp hương cầu duyên, "
     "mong gặp được người thương yêu, chân thành, cùng nhau xây dựng gia đình.",
     "Cúi xin chư vị và ngài Nguyệt Lão se duyên lành, cho con sớm gặp được nửa kia "
     "tốt tính, yêu thương nhau, vợ chồng hòa thuận."],
    "hoa quả, hương đèn, nước trà", ["cầu duyên", "tình duyên"])

add(CAUAN, "Văn khấn cầu thi cử, học hành đỗ đạt", "Trước kỳ thi",
    "Con kính lạy chư vị Tôn thần, chư vị Tiên sư.",
    ["Con tên là [Họ tên], nay chuẩn bị bước vào kỳ thi [tên kỳ thi], "
     "con thành tâm thắp hương cầu xin trí tuệ sáng suốt, tinh thần vững vàng.",
     "Cúi xin chư vị phù hộ cho con ôn tập thuận lợi, làm bài đạt kết quả tốt, "
     "sớm thành công trên con đường học vấn."],
    "hoa quả, hương đèn, nước trà", ["thi cử", "học hành"])

add(CAUAN, "Văn khấn cầu tài lộc, công việc thuận lợi", "Khởi sự làm ăn",
    "Con kính lạy chư vị Tôn thần, ngài Thần Tài, ngài Thổ Công.",
    ["Con tên là [Họ tên], nay bắt đầu việc [tên công việc], "
     "con thành tâm cầu mong công việc trôi chảy, ít trở ngại.",
     "Cúi xin chư vị phù hộ cho con làm ăn chân chính, gặp đối tác tốt, "
     "tài lộc dồi dào, giữ được thành quả lâu dài."],
    "mâm lễ, hoa quả, hương đèn, nước trà", ["tài lộc", "công việc"])

add(CAUAN, "Văn khấn cầu tự (cầu con)", "Cầu con cái",
    "Con kính lạy chư vị Tôn thần, Đức Quan Thế Âm Bồ Tát, ngài Bà Chúa.",
    ["Vợ chồng chúng con là [Họ tên], nay thành tâm dâng lễ, cầu xin một đứa con "
     "khỏe mạnh, ngoan hiền.",
     "Cúi xin chư vị từ bi gia hộ cho chúng con sớm có tin vui, "
     "mẹ tròn con vuông, gia đình đầm ấm."],
    "lễ chay, hoa quả, hương đèn", ["cầu tự", "con cái"])

add(CAUAN, "Văn khấn cầu sức khỏe cho người cao tuổi", "Ngày lễ, ngày rằm",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thắp hương cầu cho ông (bà, cha, mẹ) "
     "là [Họ tên], nay tuổi đã cao, được mạnh khỏe, minh mẫn, sống vui bên con cháu.",
     "Cúi xin chư vị phù hộ cho người cao tuổi được bình an, "
     "bệnh tật qua đi, ngày ngày vui vẻ."],
    "lễ chay, hoa quả, hương đèn", ["sức khỏe", "người cao tuổi"])

add(CAUAN, "Văn khấn cầu bình an khi đi xa", "Trước khi lên đường",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay con là [Họ tên] xin phép được lên đường đến [nơi đến] để [mục đích], "
     "con thắp hương báo cáo gia tiên và chư vị Tôn thần.",
     "Cúi xin chư vị phù hộ cho con đi đường bình an, công việc thành công, "
     "sớm về nhà an toàn."],
    "hương thơm, hoa quả, nước trà", ["đi xa", "bình an"])

add(CAUAN, "Văn khấn cầu siêu cho vật nuôi đã mất", "Khi vật nuôi qua đời",
    "Con kính lạy Đức Phật, chư vị Bồ Tát, chư vị Tôn thần.",
    ["Con tên là [Họ tên], nay con vật nuôi là [tên con vật] đã ra đi, "
     "con thành tâm thắp hương, cầu cho nó sớm siêu thoát.",
     "Cúi xin chư vị từ bi chứng giám, cho con vật nhỏ bé được đến nơi an lành, "
     "gia đình con được bình an."],
    "hương hoa, nước sạch (tùy tâm)", ["cầu siêu", "vật nuôi"],
    closing="Nam mô A Di Đà Phật! (3 lần)")

add(CAUAN, "Văn khấn cầu an cho gia đình ngày rằm cuối năm", "Rằm tháng Chạp",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày rằm tháng Chạp năm [năm], con thắp hương cầu an cho cả gia đình, "
     "tạ ơn chư vị đã phù hộ một năm qua.",
     "Cúi xin chư vị tiếp tục che chở cho gia đình con trong năm mới, "
     "tránh được tai ương, đón nhiều phúc lộc."],
    "lễ chay, hoa quả, hương đèn", ["cầu an", "cuối năm"])

VUNGMIEN = "Văn khấn vùng miền"

add(VUNGMIEN, "Văn khấn gia tiên ngày Tết (dị bản miền Bắc)", "Mùng 1 Tết",
    "Con lạy chín phương Trời, mười phương Chư Phật.\n"
    "Con kính lạy các Cụ Thổ Công, Táo Quân, Thành hoàng.\n"
    "Con kính lạy các Cụ nội ngoại [Họ tên dòng họ].",
    ["Nay là ngày mùng một tháng Giêng năm [năm], con cháu xin bưng mâm cỗ, bày bánh chưng, "
     "thắp hương mời các Cụ về ăn Tết.",
     "Các Cụ phù hộ độ trì cho con cháu mạnh khỏe, làm ăn thịnh vượng, "
     "học hành đỗ đạt, trong nhà thuận hòa."],
    "mâm cỗ Tết, bánh chưng, hoa quả, hương đèn", ["gia tiên", "Tết", "miền Bắc"],
    region="Miền Bắc")

add(VUNGMIEN, "Văn khấn gia tiên ngày Tết (dị bản miền Trung)", "Mùng 1 Tết",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Nay là ngày mùng một Tết năm [năm], con cháu dâng mâm cỗ, bánh tét, hoa quả lên bàn thờ, "
     "kính mời các bậc Tổ tiên về chứng giám.",
     "Cúi xin các bậc Tổ tiên phù hộ cho con cháu một năm mới bình an, "
     "mưa thuận gió hòa, làm ăn thuận lợi, gia đình êm ấm."],
    "mâm cỗ Tết, bánh tét, hoa quả, hương đèn", ["gia tiên", "Tết", "miền Trung"],
    region="Miền Trung")

add(VUNGMIEN, "Văn khấn gia tiên ngày Tết (dị bản miền Nam)", "Mùng 1 Tết",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại họ [Họ tên dòng họ].",
    ["Nay là ngày mùng một Tết năm [năm], con cháu bày mâm ngũ quả, bánh tét, bánh mứt, "
     "thắp hương mời ông bà về ăn Tết.",
     "Cúi xin ông bà phù hộ cho con cháu mạnh khỏe, "
     "làm ăn khấm khá, nhà cửa an vui, mọi việc hanh thông."],
    "mâm ngũ quả, bánh tét, bánh mứt, hương đèn", ["gia tiên", "Tết", "miền Nam"],
    region="Miền Nam")

add(VUNGMIEN, "Văn khấn cúng đình làng (dị bản miền Bắc)", "Lễ hội làng",
    "Con kính lạy ngài Thành hoàng làng, chư vị Tôn thần, chư vị Tiên hiền.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], nhân dân thôn [tên làng] làm lễ cúng đình, "
     "con thành tâm dâng hương hoa, lễ vật.",
     "Cúi xin ngài Thành hoàng và chư vị Tôn thần chứng giám, phù hộ cho dân làng "
     "mạnh khỏe, mùa màng bội thu, làng xóm yên vui."],
    "mâm cỗ, hoa quả, trầu cau, hương đèn", ["đình làng", "Thành hoàng", "miền Bắc"],
    region="Miền Bắc")

add(VUNGMIEN, "Văn khấn cúng miếu Bà Chúa Xứ (dị bản miền Nam)", "Lễ Bà Chúa Xứ",
    "Con kính lạy Bà Chúa Xứ Thánh Mẫu, chư vị Tôn thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con đến miếu Bà Chúa Xứ dâng hương hoa, "
     "lễ vật, cầu xin Bà phù hộ.",
     "Cúi xin Bà ban cho con và gia đình sức khỏe, bình an, "
     "làm ăn phát đạt, qua mọi khó khăn."],
    "hương hoa, hoa quả, lễ chay", ["Bà Chúa Xứ", "miền Nam"],
    region="Miền Nam")

add(VUNGMIEN, "Văn khấn cúng cá Ông (dị bản miền Trung)", "Lễ cá Ông",
    "Con kính lạy Đức Ngài Đại Càn Quốc Gia Nam Hải, chư vị Thủy thần.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con thuyền (dân làng) thành tâm cúng Ngài "
     "cầu đi biển bình an.",
     "Cúi xin Ngài phù hộ cho ngư dân ra khơi vào lặng, tôm cá đầy khoang, "
     "thuyền bè an toàn, gia đình no ấm."],
    "hương hoa, hoa quả, lễ vật", ["cá Ông", "miền Trung", "biển"],
    region="Miền Trung")

add(VUNGMIEN, "Văn khấn cúng rằm tháng Giêng (dị bản miền Trung)", "Rằm tháng Giêng",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên nội ngoại.",
    ["Hôm nay là ngày rằm tháng Giêng năm [năm], con sắm lễ chay, bánh trái, thắp hương cúng Phật, "
     "cúng gia tiên.",
     "Cúi xin chư vị phù hộ cho gia đình con năm mới an khang, "
     "công việc thuận lợi, con cháu ngoan hiền."],
    "lễ chay, hoa quả, hương đèn", ["rằm", "tháng Giêng", "miền Trung"],
    region="Miền Trung")

add(VUNGMIEN, "Văn khấn cúng ông bà ngày giỗ (dị bản miền Nam)", "Ngày giỗ",
    "Con kính lạy chư vị gia tiên nội ngoại họ [Họ tên dòng họ].\n"
    "Con kính lạy hương linh [Họ tên người quá cố].",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm] âm lịch, ngày giỗ của [Họ tên người quá cố], "
     "con cháu làm mâm cơm cúng, mời ông bà về dùng cơm.",
     "Cúi xin ông bà chứng giám lòng thành, phù hộ cho con cháu "
     "làm ăn phát đạt, gia đình hòa thuận, khỏe mạnh."],
    "mâm cơm cúng, hoa quả, trầu cau, hương đèn", ["giỗ", "miền Nam"],
    region="Miền Nam")

add(VUNGMIEN, "Văn khấn cúng nhập trạch (dị bản miền Bắc)", "Ngày nhập trạch",
    "Con kính lạy chư vị Tôn thần, ngài Thổ Công, ngài Táo Quân.",
    ["Hôm nay là ngày [ngày] tháng [tháng] năm [năm], con dọn về nhà mới tại [Địa chỉ], "
     "sắm lễ báo cáo chư vị Tôn thần.",
     "Cúi xin chư vị phù hộ cho nhà mới yên ấm, gia đình mạnh khỏe, "
     "làm ăn phát đạt, khí vượng tài vinh."],
    "mâm lễ, hoa quả, trầu cau, hương đèn", ["nhập trạch", "miền Bắc"],
    region="Miền Bắc")

add(VUNGMIEN, "Văn khấn cúng Tất niên (dị bản miền Nam)", "Tất niên",
    "Con kính lạy chư vị Tôn thần, chư vị gia tiên.",
    ["Hôm nay là ngày [ngày] tháng Chạp năm [năm], con làm mâm cơm tất niên, thắp hương mời ông bà "
     "về ăn Tết cùng con cháu.",
     "Cúi xin ông bà và chư vị Tôn thần chứng giám, phù hộ gia đình con "
     "năm mới bình an, làm ăn khấm khá, anh em sum vầy."],
    "mâm cơm tất niên, hoa quả, hương đèn", ["tất niên", "miền Nam"],
    region="Miền Nam")


def build_article(index, entry, total):
    article_id = "vk_%03d" % (index + 1)
    petition_text = "\n".join(entry["petition"])
    content_lines = [
        "## Khấn nguyện",
        OPENING,
        entry["invocation"],
        "Hôm nay, con thành tâm sắm sửa " + entry["offering"] + ", thắp nén hương thơm dâng lên trước án, kính cẩn thưa rằng:",
        petition_text,
        entry["closing"],
        OPENING,
    ]
    prose = petition_text.replace("\n", " ")
    tags = list(dict.fromkeys(entry["tags"] + [entry["category"].lower()]))
    return {
        "id": article_id,
        "title": entry["title"],
        "category": entry["category"],
        "region": entry["region"],
        "occasion": entry["occasion"],
        "content": "\n\n".join(content_lines),
        "source": SOURCE,
        "license": LICENSE,
        "version": VERSION,
        "tags": tags,
        "summary": prose[:160],
    }


def main():
    total = len(ENTRIES)
    if total != 100:
        raise SystemExit("Expected 100 entries, got %d" % total)
    articles = [build_article(i, e, total) for i, e in enumerate(ENTRIES)]
    ids = [a["id"] for a in articles]
    if len(set(ids)) != total:
        raise SystemExit("Duplicate ids")
    titles = [a["title"] for a in articles]
    if len(set(titles)) != total:
        raise SystemExit("Duplicate titles")
    out = {
        "format": "lichviet-prayers",
        "formatVersion": 1,
        "count": total,
        "generatedBy": "tools/gen_prayers.py",
        "sourceNote": SOURCE,
        "license": LICENSE,
        "articles": articles,
    }
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    target = os.path.join(root, "assets", "data", "prayers.json")
    os.makedirs(os.path.dirname(target), exist_ok=True)
    with open(target, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
    cats = {}
    for a in articles:
        cats[a["category"]] = cats.get(a["category"], 0) + 1
    print("Wrote %d articles to %s" % (total, target))
    for k, v in cats.items():
        print("  %-38s %d" % (k, v))


if __name__ == "__main__":
    main()
